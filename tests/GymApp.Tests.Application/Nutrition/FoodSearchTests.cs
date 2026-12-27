using GymApp.Modules.Nutrition.Application.Queries.SearchFoodDatabase;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>A member finds a food the way they type it on a phone.</summary>
public sealed class FoodSearchTests
{
    private static FoodDatabase Food(string arabic, string english) => FoodDatabase.Create(new FoodDatabaseDetails
    {
        Name = english, NameArabic = arabic, Category = "test", ServingSize = 100, ServingUnit = "g",
        CaloriesPerServing = 100, ProteinPerServing = 1, CarbsPerServing = 1, FatPerServing = 1,
    });

    private static readonly FoodDatabase[] Foods =
    [
        Food("أرز", "Rice"), Food("دجاج مشوي", "Grilled Chicken"), Food("سمك مشوي", "Grilled Fish"), Food("كفتة مشوية", "Grilled Kofta"), Food("تمر", "Dates"),
    ];

    [Theory]
    [InlineData("رز", "Rice")]
    [InlineData("ارز", "Rice")]
    [InlineData("أرز", "Rice")]
    [InlineData("rice", "Rice")]
    [InlineData("فراخ", "Grilled Chicken")]
    [InlineData("فراخ مشوية", "Grilled Chicken")]
    [InlineData("مشوي دجاج", "Grilled Chicken")]
    [InlineData("كفته", "Grilled Kofta")]
    [InlineData("بلح", "Dates")]
    [InlineData("GRILLED fish", "Grilled Fish")]
    [InlineData("بيتزا", "")]
    public void It_is_found_however_it_is_spelled(string typed, string found) =>
        string.Join(',', Foods.Where(new FoodSearch(typed).Finds).Select(f => f.Name)).Should().Be(found);

    [Fact]
    public void With_nothing_typed_everything_is_there() => Foods.Should().OnlyContain(f => new FoodSearch("  ").Finds(f));
}
