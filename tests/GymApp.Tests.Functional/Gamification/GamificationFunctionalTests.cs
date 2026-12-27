using System.Net;
using System.Net.Http.Json;
using GymApp.Tests.Functional.Abstractions;

namespace GymApp.Tests.Functional.Gamification;

public sealed class GamificationFunctionalTests : BaseFunctionalTest
{
    public GamificationFunctionalTests(FunctionalTestWebAppFactory factory)
        : base(factory) { }

    private const string RatingsUrl = "api/v1/gamification/trainer-ratings";

    private static object UncommentedRating(int stars) => new
    {
        GymId = Guid.NewGuid(),
        TrainerId = Guid.NewGuid(),
        ClientId = Guid.NewGuid(),
        SessionId = Guid.NewGuid(),
        Stars = stars
    };

    #region POST /api/v1/gamification/trainer-ratings

    [Fact]
    public async Task SubmitRating_InvalidStars_Returns400() =>
        AssertStatusCode(
            await CreateTraineeClient().PostAsJsonAsync(RatingsUrl, UncommentedRating(stars: 0)), // Invalid
            HttpStatusCode.BadRequest);

    [Fact]
    public async Task SubmitRating_NoToken_Returns401() =>
        AssertStatusCode(
            await AnonymousClient.PostAsJsonAsync(RatingsUrl, UncommentedRating(stars: 4)),
            HttpStatusCode.Unauthorized);

    #endregion

    #region GET /api/v1/gamification/trainers/{id}/ratings

    [Fact]
    public async Task GetTrainerRatings_NoToken_Returns401()
    {
        // Act
        var response = await AnonymousClient.GetAsync(
            $"api/v1/gamification/trainers/{Guid.NewGuid()}/ratings?gymId={Guid.NewGuid()}");

        // Assert
        AssertStatusCode(response, HttpStatusCode.Unauthorized);
    }

    #endregion

    #region GET /api/v1/gamification/trainers/{id}/public-profile

    [Fact]
    public async Task GetPublicProfile_NoToken_Returns401()
    {
        // Act
        var response = await AnonymousClient.GetAsync(
            $"api/v1/gamification/trainers/{Guid.NewGuid()}/public-profile?gymId={Guid.NewGuid()}");

        // Assert
        AssertStatusCode(response, HttpStatusCode.Unauthorized);
    }

    #endregion

    #region GET /api/v1/gamification/leaderboards/{type}

    [Fact]
    public async Task GetLeaderboard_NoToken_Returns401()
    {
        // Act
        var response = await AnonymousClient.GetAsync(
            $"api/v1/gamification/leaderboards/weight_loss?gymId={Guid.NewGuid()}");

        // Assert
        AssertStatusCode(response, HttpStatusCode.Unauthorized);
    }

    #endregion
}
