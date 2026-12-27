using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Application.Mappers;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Enums;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// What the coach wrote, a client's diet or a template of their own, as it is kept. The meal's
/// totals are added up here from its foods.
/// </summary>
internal static class WrittenDiet
{
    public static MealPlan ToPlan(DietCoach coach, WrittenDietInput diet, bool isTemplate)
    {
        var plan = MealPlan.Create(coach.TrainerId, coach.GymId, DetailsOf(diet), isTemplate);
        foreach (var day in DaysOf(plan.Id, diet))
            plan.AddDay(day);
        return plan;
    }

    public static MealPlanDetails DetailsOf(WrittenDietInput diet)
    {
        var target = diet.Target ?? new DietTargetInput(0, 0, 0, 0);
        return new MealPlanDetails
        {
            Name = diet.Name.Trim(),
            Description = diet.NameEn,
            DailyCalorieTarget = target.Calories,
            MacroTargets = new MacroTargets(target.ProteinGrams, target.CarbsGrams, target.FatGrams)
        };
    }

    public static IReadOnlyList<MealPlanDay> DaysOf(Guid planId, WrittenDietInput diet) =>
        diet.Days.Select(day => MealPlanDay.Create(planId, day.DayOfWeek, day.Meals.Select(ToMeal), SwapsOf(day))).ToList();

    private static PlannedMeal ToMeal(WrittenMealInput meal) =>
        Meal(meal.MealType, new WrittenSwapInput(meal.Name, meal.NameEn, meal.Foods)) with { Note = Blank(meal.Note) };

    /// <summary>
    /// Swaps sit at their meal's position; a meal without one keeps an empty slot so the swaps
    /// after it stay in place. No swaps at all = an empty list.
    /// </summary>
    private static IEnumerable<PlannedMeal> SwapsOf(WrittenDayInput day) =>
        day.Meals.All(m => m.Swap is null)
            ? Enumerable.Empty<PlannedMeal>()
            : day.Meals.Select(m => Meal(m.MealType, m.Swap ?? new WrittenSwapInput(string.Empty, null, new List<FoodItemDto>())));

    private static PlannedMeal Meal(string mealType, WrittenSwapInput content)
    {
        var foods = content.Foods.Select(NutritionInputMapper.ToFoodItem).ToList();
        return new PlannedMeal
        {
            MealType = Enum.Parse<MealType>(mealType, ignoreCase: true),
            Name = content.Name.Trim(),
            Description = Blank(content.NameEn),
            FoodItems = foods,
            TotalCalories = foods.Sum(f => f.Calories),
            TotalProtein = foods.Sum(f => f.Protein),
            TotalCarbs = foods.Sum(f => f.Carbs),
            TotalFat = foods.Sum(f => f.Fat)
        };
    }

    private static string? Blank(string? text) => string.IsNullOrWhiteSpace(text) ? null : text.Trim();
}
