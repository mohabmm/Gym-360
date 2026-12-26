using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// A planned meal counts as eaten when the day's food log has an entry of the same meal type with
/// the same foods (the plan's meal or its alternative) — what "أكلتها ✓" logs. Matching on foods,
/// not only the meal type, tells the two snacks of a day apart, and each entry counts for one meal
/// only, so two identical snacks need two ticks.
/// </summary>
internal static class MealsDone
{
    /// <summary>For each planned meal of the day, the log entry that ticks it (null = not eaten yet).</summary>
    public static IReadOnlyList<MealEntry?> Match(FoodLog? log, MealPlanDay day)
    {
        var free = log?.Meals.ToList() ?? new List<MealEntry>();
        return day.PlannedMeals.Select((meal, i) =>
        {
            var alternative = AlternativeAt(day, i);
            var entry = free.FirstOrDefault(e => Matches(e, meal) || (alternative is not null && Matches(e, alternative)));
            if (entry is not null)
                free.Remove(entry);
            return entry;
        }).ToList();
    }

    public static int CountDone(FoodLog? log, MealPlanDay day) => Match(log, day).Count(entry => entry is not null);

    /// <summary>The swap for the meal at <paramref name="index"/>; a slot with no foods means "no swap".</summary>
    public static PlannedMeal? AlternativeAt(MealPlanDay day, int index) =>
        day.Alternatives.ElementAtOrDefault(index) is { FoodItems.Count: > 0 } alternative ? alternative : null;

    private static bool Matches(MealEntry entry, PlannedMeal meal) =>
        entry.MealType == meal.MealType
        && entry.FoodItems.Select(f => f.Name).OrderBy(n => n).SequenceEqual(meal.FoodItems.Select(f => f.Name).OrderBy(n => n));
}
