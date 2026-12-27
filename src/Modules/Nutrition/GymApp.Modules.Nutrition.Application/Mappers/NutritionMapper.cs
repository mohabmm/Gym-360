using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Domain.Entities;

namespace GymApp.Modules.Nutrition.Application.Mappers;

internal static class NutritionMapper
{
    public static FoodLogResponse ToFoodLogResponse(FoodLog foodLog) =>
        new(
            foodLog.Id,
            foodLog.UserId,
            foodLog.Date,
            foodLog.DailyTotals.TotalCalories,
            foodLog.DailyTotals.TotalProtein,
            foodLog.DailyTotals.TotalCarbs,
            foodLog.DailyTotals.TotalFat,
            foodLog.Meals.Select(ToMealEntryDto).ToList());

    public static MealEntryDto ToMealEntryDto(MealEntry meal) =>
        new(
            meal.Id,
            meal.MealType.ToString(),
            meal.TotalCalories,
            meal.TotalProtein,
            meal.TotalCarbs,
            meal.TotalFat,
            meal.FoodItems.Select(ToFoodItemDto).ToList());

    public static FoodItemDto ToFoodItemDto(Domain.ValueObjects.FoodItem item) =>
        new(item.Name, item.Quantity, item.Unit, item.Calories, item.Protein, item.Carbs, item.Fat);

    /// <summary>The glasses in the order they were drunk; the database keeps them in no order.</summary>
    public static WaterLogResponse ToWaterLogResponse(WaterLog waterLog) =>
        new(
            waterLog.Id,
            waterLog.UserId,
            waterLog.Date,
            waterLog.TotalMl,
            waterLog.TargetMl,
            waterLog.Entries.OrderBy(e => e.LoggedAt).Select(ToWaterEntryDto).ToList());

    public static WaterEntryDto ToWaterEntryDto(WaterEntry entry) =>
        new(entry.Id, entry.AmountMl, entry.LoggedAt);

    public static MealPlanDto ToMealPlanDto(MealPlan plan) =>
        new(
            plan.Id,
            plan.TrainerId,
            plan.ClientId,
            plan.Name,
            plan.Description,
            plan.DailyCalorieTarget,
            ToMacroTargetsDto(plan.MacroTargets),
            plan.IsTemplate,
            plan.CreatedAt);

    public static MealPlanDetailDto ToMealPlanDetailDto(MealPlan plan)
    {
        // Detail = summary fields + update timestamp + days.
        var (id, trainerId, clientId, name, description, dailyCalorieTarget, macroTargets, isTemplate, createdAt) =
            ToMealPlanDto(plan);

        return new(
            id, trainerId, clientId, name, description, dailyCalorieTarget, macroTargets, isTemplate, createdAt,
            plan.UpdatedAt,
            plan.Days.OrderBy(d => PlaceInWeek(d.DayOfWeek)).Select(ToMealPlanDayDto).ToList());
    }

    /// <summary>The week starts on Saturday, as the apps show it; the database keeps the days in no order.</summary>
    private static int PlaceInWeek(DayOfWeek day) => ((int)day + 1) % 7;

    public static MacroTargetsDto ToMacroTargetsDto(Domain.ValueObjects.MacroTargets targets) =>
        new(targets.ProteinGrams, targets.CarbsGrams, targets.FatGrams);

    public static MealPlanDayDto ToMealPlanDayDto(MealPlanDay day) =>
        new(
            day.DayOfWeek,
            day.PlannedMeals.Select(ToPlannedMealDto).ToList(),
            day.Alternatives.Count > 0
                ? day.Alternatives.Select(ToPlannedMealDto).ToList()
                : null);

    public static PlannedMealDto ToPlannedMealDto(Domain.ValueObjects.PlannedMeal meal) =>
        new(
            meal.MealType.ToString(),
            meal.Name,
            meal.Description,
            meal.FoodItems.Select(ToFoodItemDto).ToList(),
            meal.TotalCalories,
            meal.TotalProtein,
            meal.TotalCarbs,
            meal.TotalFat,
            meal.Note);

    public static FoodDatabaseItemDto ToFoodDatabaseItemDto(FoodDatabase item) =>
        new(
            item.Id,
            item.Name,
            item.NameArabic,
            item.ServingSize,
            item.ServingUnit,
            item.CaloriesPerServing,
            item.ProteinPerServing,
            item.CarbsPerServing,
            item.FatPerServing,
            item.Category);
}
