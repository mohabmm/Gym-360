using System.Net;
using System.Net.Http.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Pt;

/// <summary>
/// A client used the last session and has not renewed yet: the coach's own list still opens them, to
/// show what they reached and sell the next package. Their body numbers and diet did not load.
/// </summary>
public sealed class ClientBetweenPackagesTests : BaseIntegrationTest
{
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _client = Guid.NewGuid();
    private Guid _gym;

    public ClientBetweenPackagesTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    public override async Task InitializeAsync()
    {
        _gym = await PtTestGym.RegisterAsync(Factory.Services, _client, FeatureRegistry.BusinessPreset);
        await SoldByAsync(_coach, finished: true);
    }

    [Fact]
    public async Task The_coach_still_reads_the_progress_and_diet_of_a_client_whose_package_is_finished()
    {
        (await ReadAsync(Journey)).Should().Be(HttpStatusCode.OK);
        (await ReadAsync(Diet)).Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task But_changes_nothing_until_they_renew()
    {
        var goal = await Coach().PutAsJsonAsync($"api/v1/progress/clients/{_client}/goal?gymId={_gym}", new { goal = "LoseFat" });

        goal.StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Once_the_client_trains_with_another_coach_the_old_one_no_longer_reads_them()
    {
        await SoldByAsync(Guid.NewGuid(), finished: false);

        (await ReadAsync(Journey)).Should().Be(HttpStatusCode.Forbidden);
        (await ReadAsync(Diet)).Should().Be(HttpStatusCode.Forbidden);
    }

    private string Journey => $"api/v1/progress/clients/{_client}/journey?gymId={_gym}";

    private string Diet => $"api/v1/nutrition/clients/{_client}/diet";

    private async Task<HttpStatusCode> ReadAsync(string url) => (await Coach().GetAsync(url)).StatusCode;

    private Task SoldByAsync(Guid coach, bool finished) =>
        CoachClientSeed.AssignPackageAsync(Scope.ServiceProvider, new(_gym, coach, _client), finished);

    private HttpClient Coach()
    {
        var app = CreateTrainerClient(_coach, _gym);
        app.DefaultRequestHeaders.Add("X-Gym-Id", _gym.ToString());
        return app;
    }
}
