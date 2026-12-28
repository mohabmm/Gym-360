using GymApp.Modules.Gamification.Domain.Entities;
using GymApp.Modules.Gamification.Domain.Repositories;
using GymApp.Modules.Gamification.Domain.ValueObjects;
using GymApp.Modules.Gamification.Infrastructure.Data;
using GymApp.Modules.Gamification.Shared;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Records;

/// <summary>Stars, monthly scores and what members wrote about a coach, in one gym and one month.</summary>
public sealed class CoachRatingRecordsTests : RecordsTest
{
    private readonly RecordShelf _shelf;

    public CoachRatingRecordsTests(IntegrationTestWebAppFactory factory) : base(factory) => _shelf = RecordShelf.Of<GamificationDbContext>(factory);

    private TrainerRating Rated(int stars = 5) => TrainerRating.Create(new TrainerRatingDetails
    {
        GymId = Gym, TrainerId = Coach, ClientId = Member, SessionId = Another, Stars = stars,
    }).Value;

    [Fact]
    public async Task A_coachs_stars_are_added_up_from_their_own_ratings_in_that_gym()
    {
        var ratings = GetService<ITrainerRatingRepository>();
        (await ratings.GetStarTotalsAsync(Coach, Gym)).Should().Be(StarTotals.None);
        (string, object?) At(DateTime moment) => (nameof(TrainerRating.CreatedAt), moment);
        var first = await _shelf.PutAsync(() => Rated(4), At(Noon));
        var last = await _shelf.PutAsync(() => Rated(), At(Noon.AddDays(5)));
        await _shelf.PutNeighboursAsync(() => Rated(1), (nameof(TrainerRating.GymId), Another), (nameof(TrainerRating.TrainerId), Another));
        await _shelf.PutNeighboursAsync(() => Rated(1), At(Noon.AddSeconds(-1)), At(Noon.AddDays(5).AddSeconds(1)));

        (await ratings.GetStarTotalsAsync(Coach, Gym)).Should().Be(new StarTotals(4, 11));
        (await ratings.GetByTrainerAsync(Gym, Coach, new DateTimeRange(Noon, Noon.AddDays(5)))).Select(rating => rating.Id).Should().Equal(last.Id, first.Id);
        (await ratings.GetBySessionAsync(first.SessionId))!.Id.Should().Be(first.Id);
        (await ratings.GetBySessionAsync(Another)).Should().BeNull();
    }

    private TrainerMonthlyScore Score(int month, int year) => TrainerMonthlyScore.Create(new TrainerMonthlyScoreDetails
    {
        GymId = Gym, TrainerId = Coach, Month = month, Year = year, AggregatedScore = 4m, TotalRatings = 9, UniqueClients = 6, SessionCount = 20,
    }).Value;

    private static (string, object?) Points(decimal points) => (nameof(TrainerMonthlyScore.NormalizedScore), points);

    [Fact]
    public async Task The_months_table_has_that_gyms_coaches_best_first_and_one_coach_of_the_month()
    {
        (string, object?) colleague = (nameof(TrainerMonthlyScore.TrainerId), Another);
        (string, object?) chosen = (nameof(TrainerMonthlyScore.IsCoachOfTheMonth), true);
        var second = await _shelf.PutAsync(() => Score(11, 2026), Points(70m));
        var best = await _shelf.PutAsync(() => Score(11, 2026), colleague, Points(90m), chosen);
        await _shelf.PutAsync(() => Score(10, 2026), chosen);
        await _shelf.PutAsync(() => Score(11, 2025), chosen);
        await _shelf.PutAsync(() => Score(11, 2026), chosen, (nameof(TrainerMonthlyScore.GymId), Another));
        var scores = GetService<ITrainerMonthlyScoreRepository>();

        (await scores.GetByGymAsync(Gym, 11, 2026)).Select(score => score.Id).Should().Equal(best.Id, second.Id);
        (await scores.GetCoachOfMonthAsync(Gym, 11, 2026))!.Id.Should().Be(best.Id);
        (await scores.GetCoachOfMonthAsync(Gym, 12, 2026)).Should().BeNull();
    }

    private TrainerPublicProfile Profile(params string[] waiting)
    {
        var profile = TrainerPublicProfile.Create(Coach, Gym).Value;
        profile.AddTestimonial("Approved already", approved: true);
        foreach (var words in waiting)
            profile.AddTestimonial(words, approved: false);
        return profile;
    }

    [Fact]
    public async Task Words_waiting_for_the_owner_are_listed_for_that_gym_only()
    {
        var waiting = await _shelf.PutAsync(() => Profile("Great coach"));
        await _shelf.PutNeighboursAsync(() => Profile("Elsewhere"), (nameof(TrainerPublicProfile.GymId), Another));
        await _shelf.PutNeighboursAsync(() => Profile(), (nameof(TrainerPublicProfile.TrainerId), Another));
        var profiles = GetService<ITrainerPublicProfileRepository>();

        var listed = (await profiles.ListWithPendingTestimonialsByGymAsync(Gym)).Should().ContainSingle().Subject;
        listed.Id.Should().Be(waiting.Id);
        listed.Testimonials.Select(words => words.CommentText).Should().Equal("Great coach");
        (await profiles.GetByTrainerAndGymAsync(Coach, Gym))!.Testimonials.Should().HaveCount(2);
        (await profiles.GetByTrainerAndGymAsync(Coach, Another)).Should().BeNull();
        (await profiles.FindByTestimonialIdAsync(listed.Testimonials[0].Id))!.Id.Should().Be(waiting.Id);
        (await profiles.FindByTestimonialIdAsync(Another)).Should().BeNull();
    }

    [Fact]
    public async Task The_coach_list_shows_stars_and_this_months_score_of_this_gym()
    {
        var now = DateTime.UtcNow;
        var stats = GetService<ITrainerStatsLookup>();
        await _shelf.PutNeighboursAsync(() => Profile(), (nameof(TrainerPublicProfile.GymId), Another), (nameof(TrainerPublicProfile.TrainerId), Another));
        await _shelf.PutAsync(() => Score(now.Month, now.Year - 1), Points(11m));
        await _shelf.PutAsync(() => Score(now.Month % 12 + 1, now.Year), Points(12m));
        await _shelf.PutAsync(() => Score(now.Month, now.Year), Points(13m), (nameof(TrainerMonthlyScore.GymId), Another));
        await _shelf.PutAsync(() => Score(now.Month, now.Year), Points(14m), (nameof(TrainerMonthlyScore.TrainerId), Another));
        async Task AssertStatsAsync(TrainerStats expected)
        {
            (await stats.GetAsync(Coach, Gym)).Should().Be(expected);
            (await stats.GetBatchAsync([Coach, Coach], Gym)).Should().Equal(new Dictionary<Guid, TrainerStats> { [Coach] = expected });
        }
        await AssertStatsAsync(new TrainerStats(0m, 0m));

        await _shelf.PutAsync(() => Profile(), (nameof(TrainerPublicProfile.DisplayRating), 4.5m));
        await _shelf.PutAsync(() => Score(now.Month, now.Year), Points(80m));

        await AssertStatsAsync(new TrainerStats(4.5m, 80m));
        (await stats.GetBatchAsync([], Gym)).Should().BeEmpty();
    }

    [Fact]
    public async Task Hiding_from_the_board_is_a_choice_per_gym()
    {
        LeaderboardOptOut Hidden() => LeaderboardOptOut.Create(Member, Gym, showOnLeaderboard: false).Value;
        await _shelf.PutNeighboursAsync(Hidden, (nameof(LeaderboardOptOut.GymId), Another), (nameof(LeaderboardOptOut.UserId), Another));
        var choices = GetService<ILeaderboardOptOutRepository>();
        (await choices.GetByUserAndGymAsync(Member, Gym)).Should().BeNull();

        var hidden = await _shelf.PutAsync(Hidden);

        (await choices.GetByUserAndGymAsync(Member, Gym))!.Id.Should().Be(hidden.Id);
    }
}
