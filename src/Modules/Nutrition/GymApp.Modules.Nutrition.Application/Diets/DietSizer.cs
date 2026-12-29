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

    /// <summary>A day this near the coach's target is that target; a day further off is what it adds up to.</summary>
    private const decimal NearTarget = 0.05m;

    /// <summary>
    /// The factors tried, a little past the sizes offered: portions are rounded, so the one that
    /// lands closest is not always the plain share.
    /// </summary>
    private static readonly decimal[] Factors = Enumerable.Range(50, 131).Select(i => i / 100m).ToArray();

    /// <summary>
    /// What a client eats in a day of the template: what its meals add up to, whatever target was
    /// typed over them. With food in the coach's own words that is not the whole day, so only their
    /// target can say; 0 = not known.
    /// </summary>
    public static int CaloriesOf(MealPlan template)
    {
        var target = template.DailyCalorieTarget;
        var eaten = EatenIn(template);
        var isTarget = HasTypedFoods(template) || Math.Abs(eaten - target) <= target * NearTarget;
        return (int)Math.Round(isTarget ? target : eaten);
    }

    /// <summary>Some foods are in the coach's own words, with no calories counted.</summary>
    public static bool HasTypedFoods(MealPlan template) =>
        template.Days.SelectMany(d => d.PlannedMeals).SelectMany(m => m.FoodItems).Any(DietPortions.IsTyped);

    /// <summary>The daily calories the template can be given in; null when its own are not known.</summary>
    public static DietSizeRangeDto? RangeOf(MealPlan template)
    {
        var own = CaloriesOf(template);
        if (own == 0 || EatenIn(template) == 0)
            return null;
        var min = Math.Min(own, Math.Max(LowestCalories, (int)Math.Ceiling(own * Smallest / CaloriesStep) * CaloriesStep));
        var max = Math.Min(DietCatalogQueryHandler.MaxCalories, (int)Math.Floor(own * Largest / CaloriesStep) * CaloriesStep);
        return min <= max ? new DietSizeRangeDto(min, max) : null;
    }

    /// <summary>As written always; another size within the range, or the template's own above it.</summary>
    public static bool CanBe(MealPlan template, int? calories)
    {
        if (calories is null)
            return true;
        var range = RangeOf(template);
        return range is not null && (range.Holds(calories.Value) || calories == CaloriesOf(template));
    }

    /// <summary>A new plan with the template's meals, in amounts for <paramref name="calories"/> (null = as written).</summary>
    public static MealPlan CopyOf(MealPlan template, int? calories)
    {
        var own = CaloriesOf(template);
        // As written, it is told by what its meals add up to: 1800 over meals of 387 is a number nobody eats.
        var told = calories ?? (template.DailyCalorieTarget == 0 ? 0 : own);
        var share = calories is null || own == 0 ? 1 : (decimal)calories.Value / own;
        var factor = share == 1 ? 1 : ClosestFactor(template, share);
        var plan = MealPlan.Create(template.TrainerId, template.GymId, new MealPlanDetails
        {
            Name = template.Name,
            Description = template.Description,
            DailyCalorieTarget = told,
            MacroTargets = MacrosFor(template, told)
        }, isTemplate: false);
        foreach (var day in template.Days)
            plan.AddDay(MealPlanDay.Create(plan.Id, day.DayOfWeek, Sized(day.PlannedMeals, factor), Sized(day.Alternatives, factor)));
        return plan;
    }

    /// <summary>Of the factors that land as close, the one nearest the plain share: the swaps follow it too.</summary>
    private static decimal ClosestFactor(MealPlan template, decimal share)
    {
        var wanted = EatenIn(template) * share;
        return Factors.MinBy(factor =>
            (Math.Abs(AverageDay(template.Days.Select(d => Sized(d.PlannedMeals, factor))) - wanted), Math.Abs(factor - share)));
    }

    /// <summary>The counted calories of a day, over the days written.</summary>
    private static decimal EatenIn(MealPlan template) => AverageDay(template.Days.Select(d => d.PlannedMeals));

    private static decimal AverageDay(IEnumerable<IEnumerable<PlannedMeal>> days) =>
        days.Select(meals => meals.Sum(m => m.TotalCalories)).DefaultIfEmpty(0).Average();

    /// <summary>The coach's macro targets, which go with their calorie target, for <paramref name="calories"/>.</summary>
    private static MacroTargets MacrosFor(MealPlan template, int calories)
    {
        var macros = template.MacroTargets;
        var share = template.DailyCalorieTarget == 0 ? 1 : calories / template.DailyCalorieTarget;
        return new(Math.Round(macros.ProteinGrams * share), Math.Round(macros.CarbsGrams * share), Math.Round(macros.FatGrams * share));
    }

    /// <summary>New meals every time, also as written: two plans must not share one.</summary>
    private static List<PlannedMeal> Sized(IEnumerable<PlannedMeal> meals, decimal factor) =>
        meals.Select(meal => DietPortions.Refill(meal, meal.FoodItems.Select(food => DietPortions.Scale(food, factor)).ToList())).ToList();
}
