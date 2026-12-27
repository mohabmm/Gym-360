using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Modules.Gamification.Domain.Entities;
using GymApp.Modules.Gamification.Domain.Enums;
using GymApp.Modules.Gamification.Domain.ValueObjects;
using GymApp.Modules.Gamification.Infrastructure.Data;
using GymApp.Modules.Gamification.Shared;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Gamification;

/// <summary>The leaderboards of members and coaches, read back from the real database.</summary>
public sealed class GamificationIntegrationTests : BaseIntegrationTest
{
    private const string Leaderboards = "api/v1/gamification/leaderboards";
    private const string Coaches = "api/v1/gamification/trainers";

    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();
    private readonly DateTime _now = DateTime.UtcNow;
    private readonly HttpClient _memberApp;

    public GamificationIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) => _memberApp = CreateTraineeClient(_member, _gym);

    [Theory]
    [InlineData(Leaderboards + "/attendance?gymId=11111111-1111-1111-1111-111111111111")]
    [InlineData(Leaderboards + "/my-position?gymId=11111111-1111-1111-1111-111111111111")]
    [InlineData(Coaches + "/leaderboard?gymId=11111111-1111-1111-1111-111111111111")]
    [InlineData(Coaches + "/11111111-1111-1111-1111-111111111111/public-profile?gymId=11111111-1111-1111-1111-111111111111")]
    [InlineData(Coaches + "/11111111-1111-1111-1111-111111111111/ratings?gymId=11111111-1111-1111-1111-111111111111")]
    public async Task Nothing_is_shown_without_signing_in(string url) =>
        (await HttpClient.GetAsync(url)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);

    // The three keys the member app sends.
    [Theory]
    [InlineData("attendance")]
    [InlineData("weightloss")]
    [InlineData("consistency")]
    public async Task A_gym_with_no_board_yet_shows_an_empty_one(string type)
    {
        var board = await _memberApp.ReadAsync($"{Leaderboards}/{type}?gymId={_gym}");

        board.GetProperty("entries").GetArrayLength().Should().Be(0);
        board.GetProperty("period").GetString().Should().Be($"{_now:yyyy-MM}");
    }

    private async Task SaveAsync(params object[] rows)
    {
        var db = GetService<GamificationDbContext>();
        db.AddRange(rows);
        await db.SaveChangesAsync();
    }

    private MemberLeaderboard AttendanceBoard(Guid gym, params (Guid Member, int Rank, int Visits)[] places)
    {
        var board = MemberLeaderboard.Create(gym, LeaderboardPeriod.Create(_now.Month, _now.Year), LeaderboardType.Attendance).Value;
        foreach (var (member, rank, visits) in places)
            board.AddEntry(new LeaderboardEntryDetails { MemberId = member, Rank = rank, Score = visits, IsOptedIn = true });
        return board;
    }

    [Fact]
    public async Task A_member_finds_this_gyms_order_and_their_own_place()
    {
        var first = Guid.NewGuid();
        await SaveAsync(AttendanceBoard(_gym, (_member, 2, 9), (first, 1, 14)), AttendanceBoard(Guid.NewGuid(), (_member, 1, 30)));

        var board = await _memberApp.ReadAsync($"{Leaderboards}/attendance?gymId={_gym}");

        board.GetProperty("entries").Column<Guid>("memberId").Should().Equal(first, _member);
        board.GetProperty("myPosition").GetProperty("position").GetInt32().Should().Be(2);
        (await MyPlaceAsync("Attendance")).GetProperty("rank").GetInt32().Should().Be(2);
        (await MyPlaceAsync("WeightLoss")).GetProperty("rank").ValueKind.Should().Be(JsonValueKind.Null);
    }

    private async Task<JsonElement> MyPlaceAsync(string type) =>
        (await _memberApp.ReadAsync($"{Leaderboards}/my-position?gymId={_gym}")).GetProperty("positions")
            .EnumerateArray().Single(p => p.GetProperty("leaderboardType").GetString() == type);

    [Fact]
    public async Task Leaving_the_leaderboard_is_remembered_until_the_member_comes_back()
    {
        await ShouldTakePartAsync(true);

        await ToggleAsync();
        await ShouldTakePartAsync(false);

        await ToggleAsync();
        await ShouldTakePartAsync(true);
    }

    private Task<JsonElement> ToggleAsync() => _memberApp.PutAsJsonAsync($"{Leaderboards}/opt-out", new { GymId = _gym }).DataAsync();

    private async Task ShouldTakePartAsync(bool expected) =>
        (await MyPlaceAsync("Attendance")).GetProperty("isOptedIn").GetBoolean().Should().Be(expected);

    private TrainerMonthlyScore Score(Guid gym, Guid coach, int stars, DateTime? month = null) => TrainerMonthlyScore.Create(new TrainerMonthlyScoreDetails
    {
        GymId = gym, TrainerId = coach, Month = (month ?? _now).Month, Year = (month ?? _now).Year,
        AggregatedScore = stars * 4, TotalRatings = 4, UniqueClients = 3, SessionCount = 20,
    }).Value;

    [Fact]
    public async Task The_coaches_board_lists_this_gyms_coaches_of_this_month_best_first()
    {
        Guid best = Guid.NewGuid(), second = Guid.NewGuid();
        var chosen = Score(_gym, best, stars: 5);
        chosen.SelectAsCoachOfTheMonth().IsSuccess.Should().BeTrue();
        await SaveAsync(
            Score(_gym, second, stars: 3), chosen,
            Score(_gym, second, stars: 5, _now.AddMonths(-1)), Score(Guid.NewGuid(), Guid.NewGuid(), stars: 5));

        var board = await CreateGymOwnerClient(gymId: _gym).ReadAsync($"{Coaches}/leaderboard?gymId={_gym}");

        board.Column<Guid>("trainerId").Should().Equal(best, second);
        board.Column<decimal>("averageRating").Should().Equal(5m, 3m);
        (await CoachOfTheMonthAsync(_now)).GetProperty("trainerId").GetGuid().Should().Be(best);
        (await CoachOfTheMonthAsync(_now.AddMonths(-1))).GetProperty("hasCoach").GetBoolean().Should().BeFalse();
        (await GetService<ITrainerStatsLookup>().GetAsync(best, _gym)).MonthlyScore.Should().Be(3m);
    }

    private Task<JsonElement> CoachOfTheMonthAsync(DateTime month) =>
        _memberApp.ReadAsync($"{Coaches}/coach-of-the-month?gymId={_gym}&month={month.Month}&year={month.Year}");
}
