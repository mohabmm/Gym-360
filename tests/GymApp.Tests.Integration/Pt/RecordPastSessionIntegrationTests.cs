using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Pt;

/// <summary>
/// pt.dual_session_logging over HTTP: the coach records when a session happened — today or up to
/// 7 days back. The package is deducted, the same slot is never counted twice, older is refused.
/// </summary>
public sealed class RecordPastSessionIntegrationTests : BaseIntegrationTest
{
    private const string Sessions = "api/v1/scheduling/sessions";
    private const string QuickLogUrl = $"{Sessions}/quick-log";

    private readonly Guid _coachId = Guid.NewGuid();
    private readonly Guid _traineeId = Guid.NewGuid();
    private readonly Guid _deskId = Guid.NewGuid();

    public RecordPastSessionIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    private static DateOnly CairoToday()
    {
        var cairo = TimeZoneInfo.FindSystemTimeZoneById("Africa/Cairo");
        return DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, cairo));
    }

    [Fact]
    public async Task Coach_records_a_forgotten_session_from_yesterday_once()
    {
        var coach = await ArrangeAsync(sessions: 4);
        var yesterday = CairoToday().AddDays(-1);

        var first = await RecordAsync(coach, yesterday, "18:00:00");
        first.StatusCode.Should().Be(HttpStatusCode.OK, await first.Content.ReadAsStringAsync());
        var data = await DataAsync(first);
        data.GetProperty("alreadyLogged").GetBoolean().Should().BeFalse();
        data.GetProperty("remainingSessions").GetInt32().Should().Be(3);
        data.GetProperty("date").GetString().Should().Be(yesterday.ToString("yyyy-MM-dd"));

        var again = await DataAsync(await RecordAsync(coach, yesterday, "18:00:00"));
        again.GetProperty("alreadyLogged").GetBoolean().Should().BeTrue("the same slot is not counted twice");
        again.GetProperty("sessionId").GetGuid().Should().Be(data.GetProperty("sessionId").GetGuid());

        var other = await DataAsync(await RecordAsync(coach, yesterday.AddDays(-1), "09:00:00"));
        other.GetProperty("alreadyLogged").GetBoolean().Should().BeFalse("a different past session right after still counts");
        other.GetProperty("sessionId").GetGuid().Should().NotBe(data.GetProperty("sessionId").GetGuid());
    }

    [Fact]
    public async Task More_than_seven_days_back_is_refused()
    {
        var coach = await ArrangeAsync(sessions: 2);

        var response = await RecordAsync(coach, CairoToday().AddDays(-8), "10:00:00");

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await response.Content.ReadAsStringAsync()).Should().Contain("Scheduling.QuickLog.TooOld");
    }

    // The gym removed the client while sessions were left: the coach's home kept asking for a plan for
    // someone whose page says "not found", and his recorded sessions were still counted and paid.
    [Fact]
    public async Task A_client_the_gym_removed_leaves_the_coachs_lists_and_no_session_is_recorded_for_them()
    {
        var coach = await ArrangeAsync(sessions: 4);
        (await ClientsInOverviewAsync(coach)).Should().Be(1);

        await RemoveTraineeAsync();

        (await RecordAsync(coach, CairoToday().AddDays(-1), "18:00:00")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await ClientsInOverviewAsync(coach)).Should().Be(0);
    }

    // His phone stays signed in for up to an hour after the gym removed him: he could go on taking
    // sessions off his old clients, and each one was added to what the gym owes him.
    [Fact]
    public async Task A_coach_the_gym_removed_records_no_more_sessions_from_a_phone_still_signed_in()
    {
        var coach = await ArrangeAsync(sessions: 4);
        (await RecordAsync(coach, CairoToday().AddDays(-2), "18:00:00")).StatusCode.Should().Be(HttpStatusCode.OK);

        await RemoveCoachFromAsync(Guid.Parse(coach.DefaultRequestHeaders.GetValues("X-Gym-Id").Single()));

        (await RecordAsync(coach, CairoToday().AddDays(-1), "18:00:00")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    // Wrong client, wrong day, pressed twice: nobody at the gym could take a session back unless the
    // member himself opened his app and said it was not his.
    [Fact]
    public async Task A_session_recorded_by_mistake_is_undone_by_the_coach_today_or_taken_back_by_the_desk_with_a_reason()
    {
        var coach = await ArrangeAsync(sessions: 4);
        var gym = coach.DefaultRequestHeaders.GetValues("X-Gym-Id").Single();
        var desk = CreateStaffClient(_deskId, Guid.Parse(gym));
        var yesterday = CairoToday().AddDays(-1);
        var first = (await DataAsync(await RecordAsync(coach, yesterday, "18:00:00"))).GetProperty("sessionId").GetGuid();
        var second = (await DataAsync(await RecordAsync(coach, yesterday, "20:00:00"))).GetProperty("sessionId").GetGuid();

        (await desk.PostAsync($"{Sessions}/{first}/undo", null)).StatusCode.Should().Be(HttpStatusCode.Forbidden, "undo is the coach's own");
        (await coach.PostAsync($"{Sessions}/{first}/undo", null)).StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await coach.PostAsync($"{Sessions}/{first}/undo", null)).StatusCode.Should().Be(HttpStatusCode.Conflict, "once");

        (await desk.PostAsync($"{Sessions}/{second}/reverse", null).ErrorCodeAsync()).Should().Be("Scheduling.SessionNotDisputed");
        (await desk.PostAsJsonAsync($"{Sessions}/{second}/reverse", new { reason = "عميل تاني" })).StatusCode.Should().Be(HttpStatusCode.NoContent);

        var again = await DataAsync(await RecordAsync(coach, yesterday, "18:00:00"));
        again.GetProperty("alreadyLogged").GetBoolean().Should().BeFalse("the undone one did not happen");
        again.GetProperty("remainingSessions").GetInt32().Should().Be(3, "both sessions are back in the package");
    }

    // The last session, on the wrong day: he undoes it and records the right one in the same breath,
    // seconds before the package has it back.
    [Fact]
    public async Task The_last_session_undone_can_be_recorded_right_at_once()
    {
        var coach = await ArrangeAsync(sessions: 1);
        var yesterday = CairoToday().AddDays(-1);
        var wrong = (await DataAsync(await RecordAsync(coach, yesterday, "18:00:00"))).GetProperty("sessionId").GetGuid();
        await UntilTakenOffAsync(wrong);

        (await coach.PostAsync($"{Sessions}/{wrong}/undo", null)).StatusCode.Should().Be(HttpStatusCode.NoContent);
        var right = await RecordAsync(coach, yesterday, "20:00:00");

        right.StatusCode.Should().Be(HttpStatusCode.OK, await right.Content.ReadAsStringAsync());
        (await DataAsync(right)).GetProperty("remainingSessions").GetInt32().Should().Be(0);
    }

    [Fact]
    public async Task A_time_inside_another_session_of_the_client_is_asked_about_and_recorded_on_a_yes()
    {
        var coach = await ArrangeAsync(sessions: 4);
        var yesterday = CairoToday().AddDays(-1);
        await RecordAsync(coach, yesterday, "20:00:00");

        var asked = await RecordAskingAsync(coach, yesterday, "20:30:00", askIfOverlaps: true);
        asked.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await asked.Content.ReadAsStringAsync()).Should().Contain("Scheduling.QuickLog.Overlaps").And.Contain("20:00:00");

        var backToBack = await RecordAskingAsync(coach, yesterday, "21:00:00", askIfOverlaps: true);
        backToBack.StatusCode.Should().Be(HttpStatusCode.OK, "one session after the other is an ordinary evening");

        var yes = await DataAsync(await RecordAskingAsync(coach, yesterday, "20:30:00", askIfOverlaps: false));
        yes.GetProperty("remainingSessions").GetInt32().Should().Be(1);
    }

    // Apps from before the question keep what they have: the session is recorded.
    [Fact]
    public async Task An_older_app_that_cannot_ask_records_as_before()
    {
        var coach = await ArrangeAsync(sessions: 4);
        var yesterday = CairoToday().AddDays(-1);
        await RecordAsync(coach, yesterday, "20:00:00");

        (await RecordAsync(coach, yesterday, "20:30:00")).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    private Task UntilTakenOffAsync(Guid sessionId) => ApiCalls.EventuallyAsync(async () =>
    {
        using var scope = Factory.Services.CreateScope();
        var billing = scope.ServiceProvider.GetRequiredService<BillingDbContext>();
        return await billing.SessionPackages.AnyAsync(p => p.UsageHistory.Any(u => u.SessionId == sessionId));
    }, "the package counts the session");

    private Task<HttpResponseMessage> RecordAskingAsync(HttpClient coach, DateOnly day, string start, bool askIfOverlaps) =>
        coach.PostAsJsonAsync(QuickLogUrl, new
        {
            memberId = _traineeId,
            date = day.ToString("yyyy-MM-dd"),
            startTime = start,
            askIfOverlaps,
        });

    private Task RemoveCoachFromAsync(Guid gymId) =>
        GymSeed.SaveAsync(Factory.Services, GymTrainerRequest.CreateRejected(gymId, _coachId));

    private static async Task<int> ClientsInOverviewAsync(HttpClient coach) =>
        (await PtTestGym.DataAsync(coach, "api/v1/training/coach/plan-overview")).GetProperty("clients").GetArrayLength();

    private async Task RemoveTraineeAsync()
    {
        using var scope = Factory.Services.CreateScope();
        var gyms = scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        var gym = (await gyms.Gyms.ToListAsync()).Single(g => g.MemberIds.Contains(new MemberId(_traineeId)));
        gym.RemoveMember(new MemberId(_traineeId));
        await gyms.SaveChangesAsync();
    }

    [Fact]
    public async Task Coach_records_the_session_while_it_is_going_on()
    {
        var coach = await ArrangeAsync(sessions: 3);

        var response = await coach.PostAsJsonAsync(QuickLogUrl, new { memberId = _traineeId });

        var data = await DataAsync(response);
        data.GetProperty("alreadyLogged").GetBoolean().Should().BeFalse();
        data.GetProperty("remainingSessions").GetInt32().Should().Be(2);
        data.GetProperty("date").GetString().Should().Be(CairoToday().ToString("yyyy-MM-dd"));
    }

    [Fact]
    public async Task A_session_that_has_not_started_is_refused()
    {
        var coach = await ArrangeAsync(sessions: 2);

        var response = await RecordAsync(coach, CairoToday().AddDays(1), "10:00:00");

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await response.Content.ReadAsStringAsync()).Should().Contain("Scheduling.QuickLog.NotStarted");
    }

    // The phone sent the same tap twice at the same moment (a bad line does this): the client lost
    // one session for each copy.
    [Fact]
    public async Task The_same_session_sent_several_times_at_once_takes_one_session_off_the_package()
    {
        var coach = await ArrangeAsync(sessions: 5);
        var yesterday = CairoToday().AddDays(-1);

        var answers = await Task.WhenAll(Enumerable.Range(0, 4)
            .Select(async _ => await DataAsync(await RecordAsync(coach, yesterday, "18:00:00"))));

        answers.Select(a => a.GetProperty("sessionId").GetGuid()).Distinct().Should().ContainSingle();
        answers.Count(a => !a.GetProperty("alreadyLogged").GetBoolean()).Should().Be(1, "one session was recorded");
        answers.Should().OnlyContain(a => a.GetProperty("remainingSessions").GetInt32() == 4);
    }

    // One of the copies sometimes got "something went wrong" (500): two of them waited for each other
    // in the database, and it stopped one. The coach tapped again without knowing what was saved.
    [Fact]
    public async Task However_many_copies_of_a_tap_arrive_together_every_one_is_answered()
    {
        const int taps = 25, copies = 12;
        var coach = await ArrangeAsync(sessions: taps);

        for (var tap = 0; tap < taps; tap++)
        {
            var (day, start) = (CairoToday().AddDays(-1 - tap / 8), $"{6 + tap % 8 * 2:00}:00:00");
            var answers = await Task.WhenAll(Enumerable.Range(0, copies).Select(_ => RecordAsync(coach, day, start)));

            answers.Select(a => a.StatusCode).Should().OnlyContain(status => status == HttpStatusCode.OK, $"tap {tap + 1} of {taps}");
            var recorded = await Task.WhenAll(answers.Select(DataAsync));
            recorded.Select(a => a.GetProperty("sessionId").GetGuid()).Distinct().Should().ContainSingle();
            recorded.Should().OnlyContain(a => a.GetProperty("remainingSessions").GetInt32() == taps - tap - 1);
        }
    }

    // The package is only counted down some seconds later. A coach catching up at the end of the day
    // was told "4 left" after every session, and could record more sessions than the client bought.
    [Fact]
    public async Task Sessions_recorded_one_after_the_other_each_count_and_stop_at_the_last_one_bought()
    {
        var coach = await ArrangeAsync(sessions: 2);
        var yesterday = CairoToday().AddDays(-1);

        var left = new List<int>();
        foreach (var start in new[] { "10:00:00", "14:00:00" })
            left.Add((await DataAsync(await RecordAsync(coach, yesterday, start))).GetProperty("remainingSessions").GetInt32());
        var oneTooMany = await RecordAsync(coach, yesterday, "18:00:00");

        left.Should().Equal(1, 0);
        oneTooMany.IsSuccessStatusCode.Should().BeFalse("the client bought two sessions");
    }

    // Two phones, or a phone catching up on a bad line, record two different sessions at the same
    // moment: both read "one left" and the client was charged for a session they never bought.
    [Fact]
    public async Task Different_sessions_recorded_at_the_same_moment_also_stop_at_the_last_one_bought()
    {
        var coach = await ArrangeAsync(sessions: 2);
        var yesterday = CairoToday().AddDays(-1);

        var answers = await Task.WhenAll(new[] { "08:00:00", "11:00:00", "14:00:00", "17:00:00", "20:00:00" }
            .Select(start => RecordAsync(coach, yesterday, start)));

        var recorded = answers.Where(a => a.IsSuccessStatusCode).ToList();
        recorded.Should().HaveCount(2, "the client bought two sessions");
        var left = await Task.WhenAll(recorded.Select(DataAsync));
        left.Select(a => a.GetProperty("remainingSessions").GetInt32()).Should().BeEquivalentTo(new[] { 1, 0 });
        foreach (var refused in answers.Where(a => !a.IsSuccessStatusCode))
            (await Task.FromResult(refused).ErrorCodeAsync()).Should().Be("Scheduling.NoSessionsRemaining");
    }

    private async Task<HttpClient> ArrangeAsync(int sessions)
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var desk = CreateStaffClient(_deskId, gymId);
        var coach = CreateTrainerClient(_coachId, gymId);
        foreach (var c in new[] { desk, coach })
            c.DefaultRequestHeaders.Add("X-Gym-Id", gymId.ToString());

        var assigned = await desk.PostAsJsonAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId,
            trainerId = _coachId,
            memberId = _traineeId,
            sessionCount = sessions,
            assignedBy = _deskId,
        });
        assigned.StatusCode.Should().Be(HttpStatusCode.Created, await assigned.Content.ReadAsStringAsync());
        return coach;
    }

    private Task<HttpResponseMessage> RecordAsync(HttpClient coach, DateOnly date, string startTime) =>
        coach.PostAsJsonAsync(QuickLogUrl, new
        {
            memberId = _traineeId,
            date = date.ToString("yyyy-MM-dd"),
            startTime,
            durationMinutes = 60,
        });

    private static async Task<JsonElement> DataAsync(HttpResponseMessage response)
    {
        var body = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.OK, body);
        return JsonDocument.Parse(body).RootElement.GetProperty("data").Clone();
    }
}
