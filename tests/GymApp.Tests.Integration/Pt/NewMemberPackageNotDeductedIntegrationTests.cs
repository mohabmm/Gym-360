using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Pt;

/// <summary>
/// Reported: a new member given a 3-session package shows 2 left before any session happened.
/// Assigning must not count a session: after the outbox has delivered the assignment event
/// (coach push received), the trainee, the coach and the desk all still see 3 of 3.
/// </summary>
public sealed class NewMemberPackageNotDeductedIntegrationTests : BaseIntegrationTest
{
    private static readonly TimeSpan OutboxTimeout = TimeSpan.FromSeconds(60);

    private readonly Guid _coachId = Guid.NewGuid();
    private readonly Guid _traineeId = Guid.NewGuid();
    private readonly Guid _deskId = Guid.NewGuid();

    public NewMemberPackageNotDeductedIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    [Theory]
    [InlineData(false, null)]
    [InlineData(false, 1500.0)]
    [InlineData(true, null)]
    public async Task Assigning_three_sessions_to_a_new_member_counts_none(bool isTrial, double? price)
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        await EnableStarterPlanAsync(gymId);
        var desk = Client(CreateStaffClient(_deskId, gymId), gymId);
        var coach = Client(CreateTrainerClient(_coachId, gymId), gymId);
        var trainee = Client(CreateTraineeClient(_traineeId, gymId), gymId);

        var response = await desk.PostAsJsonAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId,
            trainerId = _coachId,
            memberId = _traineeId,
            sessionCount = 3,
            assignedBy = _deskId,
            totalPrice = (decimal?)price,
            paymentMethod = price is > 0 ? "Cash" : null,
            isTrial,
        });
        response.StatusCode.Should().Be(HttpStatusCode.Created, await response.Content.ReadAsStringAsync());

        // The assignment event has gone through the outbox once the coach has the push.
        await EventuallyAsync(async () => await HasNotificationAsync(coach, "new_client_assigned"),
            "the outbox delivers the package-assigned event");
        await Task.Delay(TimeSpan.FromSeconds(5)); // let any other subscriber of the same batch finish

        await ShouldBeThreeOfThreeAsync(await SinglePackageAsync(trainee, "api/v1/billing/me/packages"), "trainee app");
        await ShouldBeThreeOfThreeAsync(await SinglePackageAsync(coach, "api/v1/billing/packages/my-clients"), "trainer app");
        await ShouldBeThreeOfThreeAsync(
            await SinglePackageAsync(desk, $"api/v1/billing/packages?memberId={_traineeId}"), "staff app");
    }

    private static HttpClient Client(HttpClient client, Guid gymId)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", gymId.ToString());
        return client;
    }

    private static Task ShouldBeThreeOfThreeAsync(JsonElement package, string view)
    {
        package.GetProperty("totalSessions").GetInt32().Should().Be(3, view);
        package.GetProperty("remainingSessions").GetInt32().Should().Be(3, $"{view}: no session was held yet");
        return Task.CompletedTask;
    }

    private static async Task<JsonElement> SinglePackageAsync(HttpClient client, string url)
    {
        var data = await PtTestGym.DataAsync(client, url);
        var items = data.ValueKind == JsonValueKind.Array ? data : data.GetProperty("items");
        return items.EnumerateArray().Should().ContainSingle($"{url} lists the one package").Subject;
    }

    private async Task EnableStarterPlanAsync(Guid gymId)
    {
        using var scope = Factory.Services.CreateScope();
        var admin = scope.ServiceProvider.GetRequiredService<IFeatureFlagAdminService>();
        (await admin.SetOverrideAsync(gymId, new FlagOverrideChange(FeatureKeys.PtStarterPlan, true, "test"),
            new AdminActor(Guid.NewGuid(), "test"))).IsSuccess.Should().BeTrue();
    }

    private static async Task<bool> HasNotificationAsync(HttpClient client, string type)
    {
        var data = await PtTestGym.DataAsync(client, "api/v1/communication/notifications?page=1&pageSize=100");
        var items = data.ValueKind == JsonValueKind.Array ? data : data.GetProperty("items");
        return items.EnumerateArray().Any(n =>
            n.GetProperty("data").TryGetProperty("type", out var t) && t.GetString() == type);
    }

    private static async Task EventuallyAsync(Func<Task<bool>> condition, string because)
    {
        var deadline = DateTime.UtcNow + OutboxTimeout;
        while (DateTime.UtcNow < deadline)
        {
            if (await condition())
                return;
            await Task.Delay(TimeSpan.FromSeconds(2));
        }

        (await condition()).Should().BeTrue(because);
    }
}
