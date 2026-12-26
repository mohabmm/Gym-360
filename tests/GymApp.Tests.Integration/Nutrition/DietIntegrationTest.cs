using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Nutrition;

/// <summary>A gym with nutrition on where a trainee has a package with a coach.</summary>
public abstract class DietIntegrationTest : BaseIntegrationTest
{
    protected const string Nutrition = "api/v1/nutrition";
    protected const string Today = "api/v1/nutrition/me/meal-plan/today";
    private static readonly TimeSpan OutboxTimeout = TimeSpan.FromSeconds(60);

    private readonly Guid _deskId = Guid.NewGuid();

    protected DietIntegrationTest(IntegrationTestWebAppFactory factory) : base(factory) { }

    protected Guid CoachId { get; } = Guid.NewGuid();
    protected Guid TraineeId { get; } = Guid.NewGuid();
    protected Guid GymId { get; private set; }

    protected string ClientDiet => $"{Nutrition}/clients/{TraineeId}/diet";

    /// <summary>A business gym (nutrition on) where the trainee has a package with the coach.</summary>
    protected async Task<(HttpClient Coach, HttpClient Trainee)> StartAsync()
    {
        GymId = await PtTestGym.RegisterAsync(Factory.Services, TraineeId, FeatureRegistry.BusinessPreset);
        var desk = CreateStaffClient(_deskId, GymId);
        var assigned = await desk.PostAsJsonAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId = GymId, trainerId = CoachId, memberId = TraineeId, sessionCount = 4, assignedBy = _deskId, isTrial = true,
        });
        assigned.StatusCode.Should().Be(HttpStatusCode.Created, await assigned.Content.ReadAsStringAsync());
        return (WithGym(CreateTrainerClient(CoachId, GymId)), WithGym(CreateTraineeClient(TraineeId, GymId)));
    }

    protected HttpClient WithGym(HttpClient client)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", GymId.ToString());
        return client;
    }

    protected static async Task<JsonElement> DataOfAsync(HttpResponseMessage response)
    {
        var text = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.OK, $"{response.RequestMessage?.RequestUri} → {text}");
        return JsonDocument.Parse(text).RootElement.GetProperty("data").Clone();
    }

    /// <summary>The member is notified of a new or changed diet; the outbox takes a few seconds.</summary>
    protected static async Task ShouldHearOfADietAsync(HttpClient trainee, int times)
    {
        var deadline = DateTime.UtcNow + OutboxTimeout;
        while (await DietNotificationsAsync(trainee) != times && DateTime.UtcNow < deadline)
            await Task.Delay(TimeSpan.FromSeconds(2));
        (await DietNotificationsAsync(trainee)).Should().Be(times);
    }

    private static async Task<int> DietNotificationsAsync(HttpClient trainee)
    {
        var data = await PtTestGym.DataAsync(trainee, "api/v1/communication/notifications?page=1&pageSize=100");
        var items = data.ValueKind == JsonValueKind.Array ? data : data.GetProperty("items");
        return items.EnumerateArray().Count(n =>
            n.GetProperty("data").TryGetProperty("type", out var t) && t.GetString() == "meal_plan_assigned");
    }
}
