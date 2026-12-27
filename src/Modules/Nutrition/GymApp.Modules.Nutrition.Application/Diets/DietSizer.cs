using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// A coach's template for one client: as written, or with every counted food made smaller or larger
/// together, so the plan keeps its shape at the client's calories. Sizes stay near what the coach
/// wrote (<see cref="RangeOf"/>); further away the portions would be ones nobody should eat.
/// </summary>
internal static class DietSizer
{
    private const decimal Smallest = 0.6m;
    private const decimal Largest = 1.6m;

    /// <summary>Nobody is sized below this, whatever the template; a lighter one can only be kept as it is.</summary>
    private const int LowestCalories = 1200;

    private const int CaloriesStep = 50;

    /// <summary>
    /// The factors tried, a little past the sizes offered: portions are rounded, so the one that
    /// lands closest is not always the plain share.
    /// </summary>
    private static readonly decimal[] Factors = Enumerable.Range(50, 131).Select(i => i / 100m).ToArray();

    /// <summary>What the template is written for: its target, or what its meals add up to in a day; 0 = not known.</summary>
    public static int CaloriesOf(MealPlan template) =>
        (int)Math.Round(template.DailyCalorieTarget > 0 ? template.DailyCalorieTarget : AverageDay(template.Days.Select(d => d.PlannedMeals)));

    /// <summary>The daily calories the template can be given in; null when none of its foods is counted.</summary>
    public static DietSizeRangeDto? RangeOf(MealPlan template)
    {
        var own = CaloriesOf(template);
        if (own == 0 || AverageDay(template.Days.Select(d => d.PlannedMeals)) == 0)
            return null;
        var min = Math.Min(own, Math.Max(LowestCalories, (int)Math.Ceiling(own * Smallest / CaloriesStep) * CaloriesStep));
        var max = Math.Min(DietCatalogQueryHandler.MaxCalories, (int)Math.Floor(own * Largest / CaloriesStep) * CaloriesStep);
        return min <= max ? new DietSizeRangeDto(min, max) : null;
    }

    public static bool CanBe(MealPlan template, int? calories) =>
        calories is null || RangeOf(template) is { } range && calories >= range.Min && calories <= range.Max;

    /// <summary>A new plan with the template's meals, in amounts for <paramref name="calories"/> (null = as written).</summary>
    public static MealPlan CopyOf(MealPlan template, int? calories)
    {
        var own = CaloriesOf(template);
        var share = calories is null || own == 0 ? 1 : (decimal)calories.Value / own;
        var factor = share == 1 ? 1 : ClosestFactor(template, share);
        var plan = MealPlan.Create(template.TrainerId, template.GymId, new MealPlanDetails
        {
            Name = template.Name,
            Description = template.Description,
            DailyCalorieTarget = calories ?? (int)template.DailyCalorieTarget,
            MacroTargets = Share(template.MacroTargets, share)
        }, isTemplate: false);
        foreach (var day in template.Days)
            plan.AddDay(MealPlanDay.Create(plan.Id, day.DayOfWeek, Sized(day.PlannedMeals, factor), Sized(day.Alternatives, factor)));
        return plan;
    }

    /// <summary>Of the factors that land as close, the one nearest the plain share: the swaps follow it too.</summary>
    private static decimal ClosestFactor(MealPlan template, decimal share)
    {
        var wanted = AverageDay(template.Days.Select(d => d.PlannedMeals)) * share;
        return Factors.MinBy(factor =>
            (Math.Abs(AverageDay(template.Days.Select(d => Sized(d.PlannedMeals, factor))) - wanted), Math.Abs(factor - share)));
    }

    private static decimal AverageDay(IEnumerable<IEnumerable<PlannedMeal>> days) =>
        days.Select(meals => meals.Sum(m => m.TotalCalories)).DefaultIfEmpty(0).Average();

    private static MacroTargets Share(MacroTargets macros, decimal share) =>
        new(Math.Round(macros.ProteinGrams * share), Math.Round(macros.CarbsGrams * share), Math.Round(macros.FatGrams * share));

    /// <summary>New meals every time, also as written: two plans must not share one.</summary>
    private static List<PlannedMeal> Sized(IEnumerable<PlannedMeal> meals, decimal factor) =>
        meals.Select(meal => DietPortions.Refill(meal, meal.FoodItems.Select(food => DietPortions.Scale(food, factor)).ToList())).ToList();
}
