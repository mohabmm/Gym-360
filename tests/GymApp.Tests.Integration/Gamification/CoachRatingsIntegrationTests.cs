using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Modules.Gamification.Shared;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Gamification;

/// <summary>Members rate their coach; the gym reads the comments before anyone else does.</summary>
public sealed class CoachRatingsIntegrationTests : BaseIntegrationTest
{
    private const string Gamification = "api/v1/gamification";

    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly HttpClient _owner;

    public CoachRatingsIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) => _owner = CreateGymOwnerClient(gymId: _gym);

    private async Task<HttpClient> NewClientOfTheCoachAsync()
    {
        var member = Guid.NewGuid();
        await CoachClientSeed.AssignPackageAsync(Scope.ServiceProvider, new(_gym, _coach, member));
        return CreateTraineeClient(member, _gym);
    }

    private Task<HttpResponseMessage> RateAsync(HttpClient member, int stars, string? comment = null, Guid? session = null) =>
        member.PostAsJsonAsync($"{Gamification}/trainer-ratings", new
        {
            GymId = _gym, TrainerId = _coach, SessionId = session ?? Guid.NewGuid(), Stars = stars, Comment = comment,
        });

    private async Task RatedByANewClientAsync(int stars, string? comment = null) =>
        await RateAsync(await NewClientOfTheCoachAsync(), stars, comment).DataAsync();

    private Task<JsonElement> CoachPageAsync() =>
        CreateTraineeClient(gymId: _gym).ReadAsync($"{Gamification}/trainers/{_coach}/public-profile?gymId={_gym}");

    // The average was never worked out: every coach showed 0 stars, whatever members gave.
    [Fact]
    public async Task Everyone_sees_the_average_of_the_stars_the_coach_got()
    {
        (await CoachPageAsync()).GetProperty("displayRating").GetDecimal().Should().Be(0m);

        await RatedByANewClientAsync(5);
        await RatedByANewClientAsync(4, "Good");
        await RatedByANewClientAsync(4);

        (await CoachPageAsync()).GetProperty("displayRating").GetDecimal().Should().Be(4.33m);
        var stats = GetService<ITrainerStatsLookup>();
        (await stats.GetAsync(_coach, _gym)).Rating.Should().Be(4.33m);
        var unrated = Guid.NewGuid();
        var staffList = await stats.GetBatchAsync(new[] { _coach, unrated, _coach }, _gym);
        staffList.Should().HaveCount(2);
        staffList[_coach].Rating.Should().Be(4.33m);
        staffList[unrated].Rating.Should().Be(0m);
    }

    [Fact]
    public async Task A_session_is_rated_once_and_only_by_someone_who_trains_with_the_coach()
    {
        var member = await NewClientOfTheCoachAsync();
        var session = Guid.NewGuid();
        await RateAsync(member, 5, session: session).DataAsync();

        (await RateAsync(member, 1, session: session)).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await RateAsync(CreateTraineeClient(gymId: _gym), 1)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await RateAsync(member, 0)).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await RateAsync(HttpClient, 5)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);

        (await CoachPageAsync()).GetProperty("displayRating").GetDecimal().Should().Be(5m);
    }

    [Fact]
    public async Task A_comment_is_public_only_after_the_gym_approves_it()
    {
        await RatedByANewClientAsync(5, "Great coach");
        await RatedByANewClientAsync(1, "Rude words");

        var pending = await PendingAsync();
        pending.Column<string>("commentText").Should().BeEquivalentTo("Great coach", "Rude words");
        (await PublicCommentsAsync()).Should().BeEmpty();

        await DecideAsync(pending, "Rude words", "rejected");
        (await PendingAsync()).Column<string>("commentText").Should().Equal(new[] { "Great coach" }, "what was decided is not asked again");
        await DecideAsync(pending, "Great coach", "approved");

        (await PublicCommentsAsync()).Should().Equal("Great coach");
        (await PendingAsync()).GetArrayLength().Should().Be(0);
    }

    private Task<JsonElement> PendingAsync() => _owner.ReadAsync($"{Gamification}/testimonials/pending?gymId={_gym}");

    private async Task<List<string>> PublicCommentsAsync() =>
        (await CoachPageAsync()).GetProperty("testimonials").Column<string>("commentText");

    private Task<JsonElement> DecideAsync(JsonElement pending, string comment, string status)
    {
        var id = pending.EnumerateArray().Single(t => t.GetProperty("commentText").GetString() == comment).GetProperty("id").GetGuid();
        return _owner.PutAsJsonAsync($"{Gamification}/testimonials/{id}/moderate", new { Status = status }).DataAsync();
    }

    [Fact]
    public async Task Only_the_gyms_managers_decide_on_comments()
    {
        await RatedByANewClientAsync(5, "Great coach");
        var id = (await PendingAsync()).Column<Guid>("id").Single();

        foreach (var other in new[] { CreateTrainerClient(_coach, _gym), CreateTraineeClient(gymId: _gym), CreateStaffClient(gymId: _gym) })
        {
            (await other.GetAsync($"{Gamification}/testimonials/pending?gymId={_gym}")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
            (await other.PutAsJsonAsync($"{Gamification}/testimonials/{id}/moderate", new { Status = "approved" }))
                .StatusCode.Should().Be(HttpStatusCode.Forbidden);
        }

        (await _owner.PutAsJsonAsync($"{Gamification}/testimonials/{Guid.NewGuid()}/moderate", new { Status = "approved" }))
            .StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await PublicCommentsAsync()).Should().BeEmpty();
    }

    // Any signed-in member could read every rating with its writer and the comments the gym had not approved.
    [Fact]
    public async Task Who_wrote_what_is_for_the_coach_and_the_gym_only()
    {
        await RatedByANewClientAsync(2, "Often late");
        var url = $"{Gamification}/trainers/{_coach}/ratings?gymId={_gym}";

        (await CreateTraineeClient(gymId: _gym).GetAsync(url)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await CreateTrainerClient(gymId: _gym).GetAsync(url)).StatusCode.Should().Be(HttpStatusCode.Forbidden);

        foreach (var reader in new[] { _owner, CreateStaffClient(gymId: _gym), CreateTrainerClient(_coach, _gym) })
            (await reader.ReadAsync(url)).Column<string>("comment").Should().Equal("Often late");

        var today = DateOnly.FromDateTime(DateTime.UtcNow);
        (await _owner.ReadAsync($"{url}&from={today:yyyy-MM-dd}&to={today:yyyy-MM-dd}")).GetArrayLength().Should().Be(1);
        (await _owner.ReadAsync($"{url}&to={today.AddDays(-1):yyyy-MM-dd}")).GetArrayLength().Should().Be(0);
    }
}
