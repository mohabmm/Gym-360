using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Nutrition;

/// <summary>
/// Ready diets as part of onboarding: the coach calculates a new member's calories, gives a
/// ready Egyptian diet scaled to them, the member is notified and ticks today's meals (once),
/// and the coach sees the week. Only the member's coach can give it; the nutrition flag closes it.
/// </summary>
public sealed class ReadyDietIntegrationTests : DietIntegrationTest
{
    public ReadyDietIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    [Fact]
    public async Task Coach_calculates_gives_a_scaled_diet_and_the_member_ticks_todays_meals_once()
    {
        var (coach, trainee) = await StartAsync();

        var target = await PostDataAsync(coach, $"{Nutrition}/calorie-target",
            new { sex = "Male", age = 30, heightCm = 180, weightKg = 80, activity = "Moderate", goal = "FatLoss" });
        target.GetProperty("calories").GetInt32().Should().Be(2210);
        target.GetProperty("proteinGrams").GetInt32().Should().Be(160);

        var diets = (await PtTestGym.DataAsync(coach, $"{Nutrition}/ready-diets?goal=FatLoss")).EnumerateArray().ToList();
        diets.Should().HaveCount(5);
        diets[0].GetProperty("key").GetString().Should().Be("fat_loss_high_protein", "the goal's diet comes first");
        diets[0].GetProperty("nameAr").GetString().Should().StartWith("تخسيس");

        var preview = await PtTestGym.DataAsync(coach, $"{Nutrition}/ready-diets/fat_loss_high_protein?calories=2210");
        preview.GetProperty("days").GetArrayLength().Should().Be(7);

        var plan = await PostDataAsync(coach, $"{Nutrition}/clients/{TraineeId}/diet", new
        {
            dietKey = "fat_loss_high_protein",
            target = new { calories = 2210, proteinGrams = 160, carbsGrams = 260, fatGrams = 60 },
        });
        plan.GetProperty("clientId").GetGuid().Should().Be(TraineeId);
        plan.GetProperty("days").GetArrayLength().Should().Be(7);
        plan.GetProperty("days").EnumerateArray().Should().OnlyContain(d => d.GetProperty("plannedMeals").GetArrayLength() == 5,
            "every day keeps its meals, also the days that repeat day A");
        plan.GetProperty("dailyCalorieTarget").GetDecimal().Should().Be(2210);

        (await PtTestGym.DataAsync(trainee, $"{Nutrition}/me/meal-plan")).GetProperty("name").GetString()
            .Should().Be("تخسيس بأكل مصري – بروتين عالي", "the member sees the plan right away");

        var today = await PtTestGym.DataAsync(trainee, Today);
        var meals = today.GetProperty("meals").EnumerateArray().ToList();
        meals.Should().HaveCount(5);
        meals.Should().OnlyContain(m => !m.GetProperty("done").GetBoolean());
        meals[0].GetProperty("alternative").GetProperty("name").GetString().Should().StartWith("بديل");

        await PostDataAsync(trainee, $"{Today}/0/done", new { alternative = false });
        var ticked = await PostDataAsync(trainee, $"{Today}/0/done", new { alternative = false });
        ticked.GetProperty("meals")[0].GetProperty("done").GetBoolean().Should().BeTrue();
        ticked.GetProperty("eatenCalories").GetDecimal()
            .Should().Be(ticked.GetProperty("meals")[0].GetProperty("meal").GetProperty("totalCalories").GetDecimal(), "a second tap logs nothing more");

        var week = (await PtTestGym.DataAsync(coach, $"{Nutrition}/clients/{TraineeId}/diet")).GetProperty("lastWeek").EnumerateArray().ToList();
        week.Should().HaveCount(7);
        week.Last().GetProperty("mealsDone").GetInt32().Should().Be(1);
        week.Last().GetProperty("mealsPlanned").GetInt32().Should().Be(5);

        await ShouldHearOfADietAsync(trainee, times: 1);
    }

    /// <summary>C-21: a diet sent to the wrong client could only be covered with another one.</summary>
    [Fact]
    public async Task A_stopped_diet_is_gone_for_the_member_and_the_one_before_it_does_not_come_back()
    {
        var (coach, trainee) = await StartAsync();
        await GiveAsync(coach);
        await GiveAsync(coach);

        (await coach.DeleteAsync($"{Nutrition}/clients/{TraineeId}/diet")).StatusCode.Should().Be(HttpStatusCode.OK);

        (await PtTestGym.DataAsync(trainee, $"{Nutrition}/me/meal-plan")).ValueKind.Should().Be(JsonValueKind.Null);
        (await PtTestGym.DataAsync(trainee, Today)).ValueKind.Should().Be(JsonValueKind.Null);
        (await PtTestGym.DataAsync(coach, $"{Nutrition}/clients/{TraineeId}/diet")).GetProperty("plan").ValueKind.Should().Be(JsonValueKind.Null);
        (await coach.DeleteAsync($"{Nutrition}/clients/{TraineeId}/diet")).StatusCode.Should().Be(HttpStatusCode.NotFound, "there is none to stop");

        await GiveAsync(coach);
        (await PtTestGym.DataAsync(trainee, $"{Nutrition}/me/meal-plan")).ValueKind.Should().Be(JsonValueKind.Object, "a new one starts as always");
    }

    [Fact]
    public async Task Ticking_the_alternative_counts_the_meal_as_eaten()
    {
        var (coach, trainee) = await StartAsync();
        await GiveAsync(coach);

        var ticked = await PostDataAsync(trainee, $"{Today}/2/done", new { alternative = true });

        ticked.GetProperty("meals")[2].GetProperty("done").GetBoolean().Should().BeTrue();
        ticked.GetProperty("meals")[2].GetProperty("ateAlternative").GetBoolean().Should().BeTrue("the card shows what was eaten");
        ticked.GetProperty("eatenCalories").GetDecimal()
            .Should().Be(ticked.GetProperty("meals")[2].GetProperty("alternative").GetProperty("totalCalories").GetDecimal());
    }

    [Fact]
    public async Task Only_the_members_coach_can_give_or_see_their_diet()
    {
        var (_, trainee) = await StartAsync();
        var stranger = CreateTrainerClient(Guid.NewGuid(), GymId);

        var give = await stranger.PostAsJsonAsync($"{Nutrition}/clients/{TraineeId}/diet", GiveBody());
        give.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await stranger.GetAsync($"{Nutrition}/clients/{TraineeId}/diet")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await trainee.PostAsJsonAsync($"{Nutrition}/clients/{TraineeId}/diet", GiveBody())).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await PtTestGym.DataAsync(trainee, Today)).ValueKind.Should().Be(JsonValueKind.Null, "no diet yet");
    }

    [Fact]
    public async Task Bad_input_is_refused_with_a_reason()
    {
        var (coach, _) = await StartAsync();

        var tooYoung = await coach.PostAsJsonAsync($"{Nutrition}/calorie-target",
            new { sex = "Female", age = 12, heightCm = 150, weightKg = 40, activity = "Light", goal = "Maintain" });
        tooYoung.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await tooYoung.Content.ReadAsStringAsync()).Should().Contain("Nutrition.Diet.InvalidBody");
        (await coach.GetAsync($"{Nutrition}/ready-diets/nope?calories=2000")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await coach.GetAsync($"{Nutrition}/ready-diets/ramadan?calories=300")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task With_nutrition_off_every_diet_endpoint_is_closed()
    {
        var (coach, trainee) = await StartAsync();
        await SetFlagAsync(FeatureKeys.Nutrition, enabled: false);

        foreach (var url in new[] { $"{Nutrition}/ready-diets", $"{Nutrition}/diet-foods", $"{Nutrition}/clients/{TraineeId}/diet" })
            (await coach.GetAsync(url)).StatusCode.Should().Be(HttpStatusCode.Forbidden, url);
        (await trainee.GetAsync(Today)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    // ------------------------------------------------------------------ helpers

    private static object GiveBody() => new
    {
        dietKey = "balanced_egyptian",
        target = new { calories = 2000, proteinGrams = 120, carbsGrams = 240, fatGrams = 55 },
    };

    private async Task GiveAsync(HttpClient coach) => await PostDataAsync(coach, $"{Nutrition}/clients/{TraineeId}/diet", GiveBody());

    private static async Task<JsonElement> PostDataAsync(HttpClient client, string url, object body) =>
        await DataOfAsync(await client.PostAsJsonAsync(url, body));

    private async Task SetFlagAsync(string key, bool enabled)
    {
        using var scope = Factory.Services.CreateScope();
        var admin = scope.ServiceProvider.GetRequiredService<IFeatureFlagAdminService>();
        (await admin.SetOverrideAsync(GymId, new FlagOverrideChange(key, enabled, "test"), new AdminActor(Guid.NewGuid(), "test")))
            .IsSuccess.Should().BeTrue();
    }
}
