using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Application.Queries.SearchFoodDatabase;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>The member writes down what they ate: the food they type has to be found, however they spell it.</summary>
public sealed class FoodSearchTests
{
    private readonly IFoodDatabaseRepository _gymFoods = Substitute.For<IFoodDatabaseRepository>();

    public FoodSearchTests() => GymHas();

    private void GymHas(params FoodDatabase[] foods) =>
        _gymFoods.GetActiveAsync(Arg.Any<CancellationToken>()).Returns(foods.ToList());

    private async Task<PagedResponse<FoodDatabaseItemDto>> Search(string typed, int page = 1, int pageSize = 20) =>
        (await new SearchFoodDatabaseQueryHandler(_gymFoods).Handle(new SearchFoodDatabaseQuery(typed, page, pageSize), default)).Value;

    private static FoodDatabase Food(string name, string nameArabic) => FoodDatabase.Create(new FoodDatabaseDetails
    {
        Name = name,
        NameArabic = nameArabic,
        ServingSize = 100,
        ServingUnit = "g",
        CaloriesPerServing = 50,
        ProteinPerServing = 1,
        CarbsPerServing = 2,
        FatPerServing = 3,
        Category = "Mine",
    });

    [Theory]
    [InlineData("فراخ")]
    [InlineData("رز")]
    [InlineData("جبنه")]
    [InlineData("CHICKEN")]
    public async Task A_member_of_a_gym_with_no_foods_of_its_own_still_finds_the_everyday_ones(string typed) =>
        (await Search(typed)).Items.Should().NotBeEmpty();

    [Fact]
    public async Task Foods_are_offered_by_weight_only_because_the_phone_asks_for_grams() =>
        (await Search("", pageSize: 200)).Items.Should().OnlyContain(f => f.ServingUnit == "g" || f.ServingUnit == "ml");

    [Fact]
    public async Task A_food_of_the_gym_is_found_whatever_way_its_letters_are_typed()
    {
        GymHas(Food("Rocket", "جِرجير أخضر"));

        (await Search("جرجير اخضر")).Items.Should().ContainSingle(f => f.NameArabic == "جِرجير أخضر");
    }

    [Fact]
    public async Task The_gyms_own_entry_replaces_the_everyday_food_of_the_same_name()
    {
        GymHas(Food("Our koshari", "كشري"));

        (await Search("كشرى")).Items.Should().ContainSingle().Which.Name.Should().Be("Our koshari");
    }

    [Fact]
    public async Task A_long_answer_comes_in_pages_and_the_same_food_keeps_its_id()
    {
        var first = await Search("", page: 1, pageSize: 5);
        var second = await Search("", page: 2, pageSize: 5);

        first.TotalCount.Should().BeGreaterThan(10);
        first.TotalPages.Should().Be((int)Math.Ceiling(first.TotalCount / 5d));
        first.Items.Select(f => f.Id).Should().NotIntersectWith(second.Items.Select(f => f.Id));
        (await Search("", page: 1, pageSize: 5)).Items.Should().Equal(first.Items);
    }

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
    public async Task A_food_of_the_gym_is_found_however_it_is_spelled_or_called(string typed, string found)
    {
        GymHas(Food("Rice", "أرز"), Food("Grilled Chicken", "دجاج مشوي"), Food("Grilled Fish", "سمك مشوي"), Food("Grilled Kofta", "كفتة مشوية"), Food("Dates", "تمر"));

        (await Search(typed)).Items.Where(f => f.Category == "Mine").Select(f => f.Name).Should().Equal(found);
    }

    [Fact]
    public async Task A_food_nobody_has_finds_nothing() => (await Search("شاورما فضائية")).Items.Should().BeEmpty();
}
