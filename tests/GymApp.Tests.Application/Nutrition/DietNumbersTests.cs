using GymApp.Modules.Nutrition.Application.Diets;
using GymApp.Modules.Nutrition.Domain.Diet;
using GymApp.Modules.Nutrition.Domain.ValueObjects;
using static GymApp.Tests.Application.Nutrition.WrittenDiets;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>The figures a coach and a member read off a diet are true for the food on the plate.</summary>
public sealed class DietNumbersTests
{
    [Fact]
    public void A_day_of_several_meals_and_foods_is_sized_and_added_up_whole()
    {
        var chicken = Rice with { Name = "فراخ مشوية (Grilled chicken)", Quantity = 200, Calories = 400, Protein = 60, Carbs = 0, Fat = 10 };
        var rice = Rice with { Quantity = 200, Calories = 260, Protein = 5, Carbs = 56, Fat = 1 };
        var written = Of();
        var days = written.Days.Select(d => d with { Meals = new() { new("Lunch", "الغدا", null, new() { chicken, rice }), new("Dinner", "العشا", null, new() { chicken, rice }) } }).ToList();
        var template = Template(written with { Days = days });

        var meals = DietSizer.CopyOf(template, 1980).Days[0].PlannedMeals;

        DietSizer.CaloriesOf(template).Should().Be(1320);
        meals.Select(m => (m.TotalCalories, m.TotalProtein, m.TotalCarbs, m.TotalFat)).Should().Equal((990, 97.5m, 84, 16.5m), (990, 97.5m, 84, 16.5m));
    }

    [Fact]
    public void Every_ready_meals_macros_explain_its_calories()
    {
        static decimal FromMacros(PlannedMeal m) => m.TotalProtein * 4 + m.TotalCarbs * 4 + m.TotalFat * 9;

        foreach (var diet in ReadyDietCatalog.All)
            foreach (var meal in diet.ScaleTo(2000).SelectMany(d => d.Meals))
                FromMacros(meal).Should().BeInRange(meal.TotalCalories * 0.8m, meal.TotalCalories * 1.2m, $"{diet.Key}: {meal.Name}");
    }

    [Fact]
    public void Diets_that_fit_anybody_come_before_those_for_another_goal() =>
        ReadyDietCatalog.ForGoal(DietGoal.FatLoss).Select(d => d.Goal == DietGoal.FatLoss ? 0 : d.Goal is null ? 1 : 2)
            .Should().BeInAscendingOrder().And.Contain([0, 1, 2]);

    // Egypt puts its clock forward at midnight on the last Friday of April: that day starts at 01:00.
    [Theory]
    [InlineData("2026-12-27", "2026-12-26T22:00:00Z")]
    [InlineData("2026-07-01", "2026-06-30T21:00:00Z")]
    [InlineData("2026-04-24", "2026-04-23T22:00:00Z")]
    public void A_day_starts_at_midnight_in_cairo(string day, string utc) =>
        DietCalendar.StartOf(DateOnly.Parse(day)).Should().Be(DateTime.Parse(utc).ToUniversalTime());
}
