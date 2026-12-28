using GymApp.Modules.Nutrition.Application.Diets;
using GymApp.Modules.Nutrition.Application.DTOs;

namespace GymApp.Modules.Nutrition.Application.Queries.SearchFoodDatabase;

/// <summary>
/// The Egyptian foods the coaches' diets are written with, so a member finds them in every gym.
/// Only the ones measured in grams or millilitres: the phone asks how many grams were eaten.
/// </summary>
internal static class EverydayFoods
{
    public static readonly IReadOnlyList<FoodDatabaseItemDto> All =
        DietFoods.All.Where(food => food.Serving.Unit != "pc").Select(ToItem).ToArray();

    private static FoodDatabaseItemDto ToItem(DietFood food)
    {
        var usual = food.For(food.Usual);
        return new FoodDatabaseItemDto(
            Guid.NewGuid(),
            food.NameEn,
            food.NameAr,
            food.Usual,
            food.Serving.Unit,
            usual.Calories,
            usual.Protein,
            usual.Carbs,
            usual.Fat,
            "Everyday");
    }
}
