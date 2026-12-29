using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Pt;

/// <summary>
/// D-21 with real sessions: what reception puts right stays visible afterwards, for the desk, the coach
/// and the member, and each of the two is told once.
/// </summary>
public sealed class WrongSaleAndSessionTests : BaseIntegrationTest
{
    private const string Sessions = "api/v1/scheduling/sessions";
    private const string Packages = "api/v1/billing/packages";

    private readonly Guid _coachId = Guid.NewGuid();
    private readonly Guid _memberId = Guid.NewGuid();
    private Guid _gymId;
    private Guid _package;

    public WrongSaleAndSessionTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private HttpClient Desk => InTheGym(CreateStaffClient(Guid.NewGuid(), _gymId));
    private HttpClient Coach => InTheGym(CreateTrainerClient(_coachId, _gymId));
    private HttpClient Member => InTheGym(CreateTraineeClient(_memberId));

    /// <summary>Ten sessions for 2,000, all paid.</summary>
    public override async Task InitializeAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _memberId);
        _package = (await Desk.CreateAsync($"{Packages}/quick-assign", new
        {
            gymId = _gymId, trainerId = _coachId, memberId = _memberId, sessionCount = 10, totalPrice = 2000m, paymentMethod = "Cash",
        })).GetGuid();
    }

    private HttpClient InTheGym(HttpClient client)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", _gymId.ToString());
        return client;
    }

    /// <summary>Records sessions of yesterday, and waits until the package counted them all.</summary>
    private async Task<List<Guid>> TrainAsync(params string[] times)
    {
        var yesterday = DateOnly.FromDateTime(DateTime.UtcNow.AddHours(2)).AddDays(-1).ToString("yyyy-MM-dd");
        var recorded = new List<Guid>();
        foreach (var startTime in times)
        {
            var session = await Coach.PostAsync($"{Sessions}/quick-log", new { memberId = _memberId, date = yesterday, startTime, durationMinutes = 60 }).DataAsync();
            recorded.Add(session.GetProperty("sessionId").GetGuid());
        }

        await UntilAsync(p => p.GetProperty("remainingSessions").GetInt32() == 10 - times.Length, "every session is counted");
        return recorded;
    }

    private async Task<JsonElement> PackageAsync(HttpClient reader) =>
        (await reader.GetDataAsync($"{Packages}?memberId={_memberId}")).EnumerateArray().Single();

    private Task UntilAsync(Func<JsonElement, bool> holds, string because) =>
        ApiCalls.EventuallyAsync(async () => holds(await PackageAsync(Desk)), because);

    private async Task<JsonElement> SessionAsync(HttpClient reader, Guid session) =>
        (await reader.GetDataAsync($"{Sessions}?memberId={_memberId}&page=1&pageSize=50")).GetProperty("items").EnumerateArray()
        .Single(s => s.GetProperty("id").GetGuid() == session);

    private Task<HttpResponseMessage> CancelAsync(decimal givenBack = 1400m) => Desk.PostAsync($"{Packages}/{_package}/cancel",
        new { reason = "اتباعت غلط", givenBack, paymentMethod = "Cash", paymentId = Guid.NewGuid() });

    private static async Task<int> NoticesAsync(HttpClient person, string title) =>
        (await person.GetDataAsync("api/v1/communication/notifications?page=1&pageSize=100")).GetProperty("items").EnumerateArray()
        .Count(n => n.GetRawText().Contains(title));

    [Fact]
    public async Task What_was_cancelled_stays_on_the_package_for_the_coach_and_the_member_who_are_told_once_each()
    {
        await TrainAsync("10:00:00", "14:00:00", "18:00:00");

        await CancelAsync().DataAsync();

        var forCoach = await PackageAsync(Coach);
        forCoach.GetProperty("cancelledSessions").GetInt32().Should().Be(7);
        forCoach.GetProperty("cancelReason").ValueKind.Should().Be(JsonValueKind.Null, "the desk's words stay at the desk");
        forCoach.GetProperty("givenBackAmount").ValueKind.Should().Be(JsonValueKind.Null, "a coach is not told about money");
        var forMember = (await Member.GetDataAsync("api/v1/billing/me/packages?status=All&page=1&pageSize=20")).GetProperty("items")[0];
        forMember.GetProperty("cancelledSessions").GetInt32().Should().Be(7);
        forMember.GetProperty("status").GetString().Should().Be("Cancelled");

        await ApiCalls.EventuallyAsync(async () => await NoticesAsync(Member, "package_cancelled") > 0 && await NoticesAsync(Coach, "package_cancelled") > 0, "both are told");
        (await NoticesAsync(Member, "package_cancelled")).Should().Be(1);
        (await NoticesAsync(Coach, "package_cancelled")).Should().Be(1);
    }

    [Fact]
    public async Task While_the_member_objects_to_a_session_the_desk_answers_that_first()
    {
        var sessions = await TrainAsync("10:00:00", "14:00:00");
        (await Member.PostAsJsonAsync($"{Sessions}/{sessions[0]}/member-dispute", new { reason = "ماحضرتش" })).IsSuccessStatusCode.Should().BeTrue();

        (await CancelAsync(0m).ErrorCodeAsync()).Should().Be("Billing.SessionUnderReview.Conflict");

        (await Desk.PostAsync($"{Sessions}/{sessions[0]}/dispute/reject", null)).IsSuccessStatusCode.Should().BeTrue();
        await CancelAsync(0m).DataAsync();
    }

    // Recorded by the coach in the same second the desk cancels: it did happen, and the money to give back
    // was worked out without it. The desk is told to look again, and then sees it.
    [Fact]
    public async Task A_session_recorded_a_moment_before_the_cancel_is_counted_first()
    {
        await TrainAsync("10:00:00");
        var yesterday = DateOnly.FromDateTime(DateTime.UtcNow.AddHours(2)).AddDays(-1).ToString("yyyy-MM-dd");
        await Coach.PostAsync($"{Sessions}/quick-log", new { memberId = _memberId, date = yesterday, startTime = "20:00:00", durationMinutes = 60 }).DataAsync();

        (await CancelAsync(1800m).ErrorCodeAsync()).Should().Be("Billing.PackageSessions.Conflict");
        await UntilAsync(p => p.GetProperty("remainingSessions").GetInt32() == 8, "it is counted a moment later");
        await CancelAsync(1600m).DataAsync();

        var package = await PackageAsync(Desk);
        (package.GetProperty("amountDue").GetDecimal(), package.GetProperty("cancelledSessions").GetInt32()).Should().Be((400m, 8));
    }

    // Two at the desk, the owner and the coach, all on the same wrong session: the member read it four times.
    [Fact]
    public async Task A_session_taken_back_by_several_people_at_once_is_taken_back_once_and_told_once()
    {
        var recorded = await Coach.PostAsync($"{Sessions}/quick-log", new { memberId = _memberId }).DataAsync();
        var session = $"{Sessions}/{recorded.GetProperty("sessionId").GetGuid()}";
        var owner = InTheGym(CreateGymOwnerClient(gymId: _gymId));

        var answers = await Task.WhenAll(
            Coach.PostAsync($"{session}/undo", null),
            Desk.PostAsync($"{session}/reverse", new { reason = "عضو تاني" }),
            owner.PostAsync($"{session}/reverse", new { reason = "عضو تاني" }),
            Desk.PostAsync($"{session}/reverse", new { reason = "مش هو" }));

        answers.Count(a => a.IsSuccessStatusCode).Should().Be(1);
        answers.Should().OnlyContain(a => (int)a.StatusCode < 500);
        await ApiCalls.EventuallyAsync(async () => await NoticesAsync(Member, "session_reversed") > 0, "the member is told");
        await Task.Delay(TimeSpan.FromSeconds(3));
        (await NoticesAsync(Member, "session_reversed")).Should().Be(1);
        await UntilAsync(p => p.GetProperty("remainingSessions").GetInt32() == 10, "it is back in the package");
    }

    [Fact]
    public async Task A_session_taken_back_stays_in_the_list_with_when_and_why_and_names_its_package_to_the_desk()
    {
        var session = (await TrainAsync("10:00:00"))[0];

        await Desk.PostAsync($"{Sessions}/{session}/reverse", new { reason = "اتسجلت لعضو تاني" }).ShouldBeAsync(HttpStatusCode.NoContent);

        var forDesk = await SessionAsync(Desk, session);
        forDesk.GetProperty("packageId").GetGuid().Should().Be(_package);
        forDesk.GetProperty("takenBack").GetProperty("reason").GetString().Should().Be("اتسجلت لعضو تاني");
        forDesk.GetProperty("takenBack").GetProperty("at").ValueKind.Should().Be(JsonValueKind.String);
        (await SessionAsync(Coach, session)).GetProperty("takenBack").GetProperty("reason").GetString().Should().Be("اتسجلت لعضو تاني");
        var forMember = (await SessionAsync(Member, session)).GetProperty("takenBack");
        forMember.GetProperty("byCoach").GetBoolean().Should().BeFalse();
        forMember.GetProperty("reason").ValueKind.Should().Be(JsonValueKind.Null);
        (await Member.GetDataAsync($"{Sessions}/{session}")).GetProperty("cancellationReason").ValueKind.Should().Be(JsonValueKind.Null);
        await UntilAsync(p => p.GetProperty("remainingSessions").GetInt32() == 10, "it is back in the package");
    }

    [Fact]
    public async Task A_session_taken_back_after_the_cancel_makes_what_is_owed_smaller_and_opens_nothing()
    {
        var session = (await TrainAsync("10:00:00", "14:00:00"))[0];
        await CancelAsync(1600m).DataAsync();

        await Desk.PostAsync($"{Sessions}/{session}/reverse", new { reason = "اليوم غلط" }).ShouldBeAsync(HttpStatusCode.NoContent);

        await UntilAsync(p => p.GetProperty("amountDue").GetDecimal() == 200m, "one session of 200 stays");
        var package = await PackageAsync(Desk);
        package.GetProperty("status").GetString().Should().Be("Cancelled");
        package.GetProperty("paidAmount").GetDecimal().Should().Be(400m, "200 of it is the member's to get back");
    }
}
