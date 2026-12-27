using GymApp.Modules.Nutrition.Application.Diets;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Domain.Entities;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>Diets as a coach writes them: one lunch on every day, called "تنشيف" unless changed.</summary>
internal static class WrittenDiets
{
    /// <summary>300 g of rice that is a round 2000 kcal, to size with easy numbers.</summary>
    public static FoodItemDto Rice { get; } = new("رز مطبوخ (Cooked rice)", 300, "g", 2000, 40, 430, 5);

    /// <summary>A line in the coach's own words: no amount and no calories.</summary>
    public static FoodItemDto Typed { get; } = new("فول وعيش", 1, "", 0, 0, 0, 0);

    public static DietTargetInput Of2000 { get; } = new(2000, 100, 200, 50);

    public static WrittenDietInput Of(params FoodItemDto[] foods) =>
        Of(new WrittenMealInput("Lunch", "الغدا", "Lunch", foods.Length == 0 ? new() { Rice } : foods.ToList()));

    public static WrittenDietInput Of(WrittenMealInput meal) =>
        new("تنشيف", null, null, Enum.GetValues<DayOfWeek>().Select(d => new WrittenDayInput(d, new() { meal })).ToList());

    public static MealPlan TemplateOf(this DietCoach coach, WrittenDietInput diet) => WrittenDiet.ToPlan(coach, diet, isTemplate: true);

    public static MealPlan Template(WrittenDietInput diet) => new DietCoach(Guid.NewGuid(), Guid.NewGuid()).TemplateOf(diet);
}
