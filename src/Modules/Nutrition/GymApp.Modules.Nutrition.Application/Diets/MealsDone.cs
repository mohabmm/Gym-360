using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// A planned meal counts as eaten when the day's food log has an entry of the same meal type with
/// the same foods (the plan's meal or its alternative) — what "أكلتها ✓" logs. Matching on foods,
/// not only the meal type, tells the two snacks of a day apart, and each entry counts for one meal
/// only, so two identical snacks need two ticks. What is left is compared loosely, so a meal the
/// member already ate stays ticked when the coach adds or removes a food of it later that day.
/// </summary>
internal static class MealsDone
{
    /// <summary>For each planned meal of the day, the log entry that ticks it (null = not eaten yet).</summary>
    public static IReadOnlyList<MealEntry?> Match(FoodLog? log, MealPlanDay day)
    {
        var free = log?.Meals.ToList() ?? new List<MealEntry>();
        var done = new MealEntry?[day.PlannedMeals.Count];
        Take(done, free, (entry, i) => SameFoods(entry, day.PlannedMeals[i]));
        Take(done, free, (entry, i) => AlternativeAt(day, i) is { } swap && SameFoods(entry, swap));
        Take(done, free, (entry, i) => MostlySameFoods(entry, day.PlannedMeals[i]));
        return done;
    }

    /// <summary>Gives each meal with no entry yet the first free one that fits it.</summary>
    private static void Take(MealEntry?[] done, List<MealEntry> free, Func<MealEntry, int, bool> fits)
    {
        for (var i = 0; i < done.Length; i++)
        {
            if (done[i] is not null || free.Find(entry => fits(entry, i)) is not { } entry)
                continue;
            done[i] = entry;
            free.Remove(entry);
        }
    }

    /// <summary>The entry that ticks the meal at <paramref name="index"/> is its alternative, not the meal itself.</summary>
    public static bool IsAlternative(MealEntry? entry, MealPlanDay day, int index) =>
        entry is not null && AlternativeAt(day, index) is { } swap && SameFoods(entry, swap);

    public static int CountDone(FoodLog? log, MealPlanDay day) => Match(log, day).Count(entry => entry is not null);

    /// <summary>
    /// The swap for the meal at <paramref name="index"/>; a slot with no foods, or with the meal's
    /// own foods, means "no swap".
    /// </summary>
    public static PlannedMeal? AlternativeAt(MealPlanDay day, int index) =>
        day.Alternatives.ElementAtOrDefault(index) is { FoodItems.Count: > 0 } swap && !SameFoods(swap, day.PlannedMeals[index])
            ? swap : null;

    private static bool SameFoods(MealEntry entry, PlannedMeal meal) =>
        entry.MealType == meal.MealType && Names(entry.FoodItems).SequenceEqual(Names(meal.FoodItems));

    private static bool SameFoods(PlannedMeal one, PlannedMeal other) => Names(one.FoodItems).SequenceEqual(Names(other.FoodItems));

    /// <summary>More than half of the longer of the two lists is in both.</summary>
    private static bool MostlySameFoods(MealEntry entry, PlannedMeal meal)
    {
        var shared = Names(entry.FoodItems).Intersect(Names(meal.FoodItems)).Count();
        return entry.MealType == meal.MealType && shared * 2 > Math.Max(entry.FoodItems.Count, meal.FoodItems.Count);
    }

    private static IEnumerable<string> Names(IEnumerable<FoodItem> foods) => foods.Select(f => f.Name).Order(StringComparer.Ordinal);
}
