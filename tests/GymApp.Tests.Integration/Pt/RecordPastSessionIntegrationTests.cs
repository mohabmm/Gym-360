using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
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
    private const string QuickLogUrl = "api/v1/scheduling/sessions/quick-log";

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
