using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Nutrition;

/// <summary>
/// The coach writes a client's diet meal by meal and changes it; the member sees each version right
/// away, ticks meals and takes a tick back. Only the member's coach can write it.
/// </summary>
public sealed class WrittenDietIntegrationTests : DietIntegrationTest
{
    public WrittenDietIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    [Fact]
    public async Task Coach_writes_a_diet_and_changes_it_and_the_member_sees_each_right_away()
    {
        var (coach, trainee) = await StartAsync();
        var foods = (await PtTestGym.DataAsync(coach, $"{Nutrition}/diet-foods")).EnumerateArray().ToList();
        foods.Should().Contain(f => f.GetProperty("nameAr").GetString() == "عيش بلدي" && f.GetProperty("step").GetDecimal() == 0.25m);

        await WriteAsync(coach, Written("رز مطبوخ (Cooked rice)", isEdit: false));

        var today = await PtTestGym.DataAsync(trainee, Today);
        today.GetProperty("planName").GetString().Should().Be("خطة أكل كابتن");
        var meal = today.GetProperty("meals")[1].GetProperty("meal");
        meal.GetProperty("note").GetString().Should().Be("بعد التمرين بساعة");
        meal.GetProperty("totalCalories").GetDecimal().Should().Be(195);
        today.GetProperty("meals")[0].GetProperty("alternative").ValueKind.Should().Be(JsonValueKind.Null);
        today.GetProperty("meals")[1].GetProperty("alternative").GetProperty("name").GetString().Should().Be("مكرونة");
        await TickAsync(trainee, 0);

        await WriteAsync(coach, Written("مكرونة مسلوقة (Boiled pasta)", isEdit: true));

        var changed = await PtTestGym.DataAsync(trainee, Today);
        changed.GetProperty("meals")[1].GetProperty("meal").GetProperty("foodItems")[0].GetProperty("name").GetString().Should().StartWith("مكرونة");
        changed.GetProperty("meals")[0].GetProperty("done").GetBoolean().Should().BeTrue("breakfast did not change, so its tick stays");
        var week = (await PtTestGym.DataAsync(coach, ClientDiet)).GetProperty("lastWeek").EnumerateArray().ToList();
        week.Sum(d => d.GetProperty("mealsPlanned").GetInt32()).Should().Be(2, "days before the first plan ask for nothing");
        await ShouldHearOfADietAsync(trainee, times: 2);
    }

    [Fact]
    public async Task A_tick_by_mistake_is_taken_back()
    {
        var (coach, trainee) = await StartAsync();
        await WriteAsync(coach, Written("رز مطبوخ (Cooked rice)", isEdit: false));
        await TickAsync(trainee, 1);

        var undone = await DataOfAsync(await trainee.DeleteAsync($"{Today}/1/done"));

        undone.GetProperty("meals")[1].GetProperty("done").GetBoolean().Should().BeFalse();
        (await PtTestGym.DataAsync(trainee, Today)).GetProperty("eatenCalories").GetDecimal().Should().Be(0);
    }

    [Fact]
    public async Task A_tap_on_the_plan_before_the_change_is_refused_and_an_old_app_still_ticks()
    {
        var (coach, trainee) = await StartAsync();
        await WriteAsync(coach, Written("رز مطبوخ (Cooked rice)", isEdit: false));

        var stale = await trainee.PostAsJsonAsync($"{Today}/0/done", new { alternative = false, planId = Guid.NewGuid() });

        stale.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await PtTestGym.DataAsync(trainee, Today)).GetProperty("meals")[0].GetProperty("done").GetBoolean().Should().BeFalse();
        await TickAsync(trainee, 0);
        (await PtTestGym.DataAsync(trainee, Today)).GetProperty("meals")[0].GetProperty("done").GetBoolean().Should().BeTrue();
    }

    [Fact]
    public async Task Another_coach_and_an_empty_plan_are_refused()
    {
        var (coach, trainee) = await StartAsync();
        var stranger = WithGym(CreateTrainerClient(Guid.NewGuid(), GymId));

        (await stranger.PutAsJsonAsync(ClientDiet, Written("رز", isEdit: false))).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await trainee.PutAsJsonAsync(ClientDiet, Written("رز", isEdit: false))).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await coach.PutAsJsonAsync(ClientDiet, new { name = "فاضية", days = Array.Empty<object>() })).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    // ------------------------------------------------------------------ helpers

    private async Task WriteAsync(HttpClient coach, object diet) => await DataOfAsync(await coach.PutAsJsonAsync(ClientDiet, diet));

    /// <summary>As the installed apps from before this feature do: without the plan they show.</summary>
    private static async Task TickAsync(HttpClient trainee, int index) =>
        await DataOfAsync(await trainee.PostAsJsonAsync($"{Today}/{index}/done", new { alternative = false }));

    /// <summary>The same two meals every day: a typed breakfast, and a lunch of <paramref name="food"/> with a swap and a note.</summary>
    private static object Written(string food, bool isEdit)
    {
        object Food(string name, decimal kcal) => new { name, quantity = 1, unit = kcal > 0 ? "g" : "", calories = kcal, protein = 0, carbs = 0, fat = 0 };
        var meals = new object[]
        {
            new { mealType = "breakfast", name = "الفطار: فول بالليمون", foods = new[] { Food("طبق فول بالليمون", 0) } },
            new
            {
                mealType = "lunch", name = "الغدا", note = "بعد التمرين بساعة", foods = new[] { Food(food, 195) },
                swap = new { name = "مكرونة", foods = new[] { Food("مكرونة", 200) } },
            },
        };
        return new { name = "خطة أكل كابتن", isEdit, days = Enum.GetNames<DayOfWeek>().Select(d => new { dayOfWeek = char.ToLowerInvariant(d[0]) + d[1..], meals }) };
    }
}
