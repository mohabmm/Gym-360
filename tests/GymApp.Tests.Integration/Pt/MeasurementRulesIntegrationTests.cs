using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Pt;

/// <summary>
/// Measurements on a real SQL Server: the coach records the first check-in only (and may redo it
/// that day), the member logs the next ones, a second save the same day updates that day's entry,
/// and an entry dated by an Egyptian phone (UTC+1 day) shows right away.
/// </summary>
public sealed class MeasurementRulesIntegrationTests : BaseIntegrationTest
{
    private const string MemberLog = "api/v1/progress/body-metrics";
    private const string CoachLog = "api/v1/progress/body-metrics/client";
    private const string Journey = "api/v1/progress/journey";

    private readonly Guid _traineeId = Guid.NewGuid();
    private readonly Guid _coachId = Guid.NewGuid();
    private readonly Guid _deskId = Guid.NewGuid();
    private Guid _gymId;

    public MeasurementRulesIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    [Fact]
    public async Task The_coach_measures_the_first_check_in_and_may_redo_it_that_day_only()
    {
        var (coach, trainee) = await StartAsync();

        (await CoachLogsAsync(coach, Day(-2), 90m)).StatusCode.Should().Be(HttpStatusCode.Created);
        (await CoachLogsAsync(coach, Day(-2), 89m)).StatusCode.Should().Be(HttpStatusCode.Created, "the same day is a correction");

        var later = await CoachLogsAsync(coach, Day(0), 88m);
        later.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await later.Content.ReadAsStringAsync()).Should().Contain("Progress.CoachMeasurement.Forbidden");

        (await MemberLogsAsync(trainee, Day(0), 88m)).StatusCode.Should().Be(HttpStatusCode.Created);
        (await WeightsAsync(trainee)).Should().Equal(89m, 88m);
    }

    [Fact]
    public async Task A_second_save_on_the_same_day_updates_that_day()
    {
        var (_, trainee) = await StartAsync();

        var first = await MemberLogsAsync(trainee, Day(0), 80m);
        var second = await MemberLogsAsync(trainee, Day(0), 79.5m);

        second.StatusCode.Should().Be(HttpStatusCode.Created, await second.Content.ReadAsStringAsync());
        (await IdOf(second)).Should().Be(await IdOf(first), "it is the same day's entry");
        (await WeightsAsync(trainee)).Should().Equal(79.5m);
    }

    [Fact]
    public async Task An_entry_dated_tomorrow_in_UTC_shows_at_once()
    {
        var (_, trainee) = await StartAsync();

        (await MemberLogsAsync(trainee, Day(1), 77m)).StatusCode.Should().Be(HttpStatusCode.Created);

        (await WeightsAsync(trainee)).Should().Equal(77m);
    }

    [Theory]
    [InlineData("Fly", 70)]
    [InlineData("7", 70)]
    [InlineData("LoseFat", 0)]
    [InlineData("LoseFat", 501)]
    public async Task A_goal_that_makes_no_sense_is_refused_and_the_old_one_stays(string goal, int targetWeight)
    {
        var (_, trainee) = await StartAsync();
        await trainee.PutAsJsonAsync("api/v1/progress/goal", new { goal = "BuildMuscle", targetWeight = 85m }).ShouldBeAsync(HttpStatusCode.OK);

        await trainee.PutAsJsonAsync("api/v1/progress/goal", new { goal, targetWeight }).ShouldBeAsync(HttpStatusCode.BadRequest);

        var kept = (await PtTestGym.DataAsync(trainee, Journey)).GetProperty("goal");
        (kept.GetProperty("goal").GetString(), kept.GetProperty("targetWeight").GetDecimal()).Should().Be(("BuildMuscle", 85m));
    }

    // ------------------------------------------------------------------ helpers

    private static string Day(int fromToday) =>
        DateOnly.FromDateTime(DateTime.UtcNow).AddDays(fromToday).ToString("yyyy-MM-dd");

    private async Task<(HttpClient Coach, HttpClient Trainee)> StartAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var desk = WithGym(CreateStaffClient(_deskId, _gymId));
        (await desk.PostAsJsonAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId = _gymId, trainerId = _coachId, memberId = _traineeId, sessionCount = 2, assignedBy = _deskId, isTrial = true,
        })).StatusCode.Should().Be(HttpStatusCode.Created);
        return (WithGym(CreateTrainerClient(_coachId, _gymId)), WithGym(CreateTraineeClient(_traineeId, _gymId)));
    }

    private HttpClient WithGym(HttpClient client)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", _gymId.ToString());
        return client;
    }

    private Task<HttpResponseMessage> CoachLogsAsync(HttpClient coach, string date, decimal weight) =>
        coach.PostAsJsonAsync(CoachLog, new { clientId = _traineeId, gymId = _gymId, date, weight, weightUnit = "kg" });

    private static Task<HttpResponseMessage> MemberLogsAsync(HttpClient trainee, string date, decimal weight) =>
        trainee.PostAsJsonAsync(MemberLog, new { date, weight, weightUnit = "kg" });

    private static async Task<IReadOnlyList<decimal>> WeightsAsync(HttpClient trainee) =>
        (await PtTestGym.DataAsync(trainee, Journey)).GetProperty("entries").EnumerateArray()
            .Select(e => e.GetProperty("weight").GetDecimal()).ToList();

    private static async Task<string> IdOf(HttpResponseMessage response) =>
        JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement.GetProperty("data").ToString();
}
