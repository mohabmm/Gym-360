using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>Amounts a person can serve, and meal names that stay true to them.</summary>
internal static class DietPortions
{
    private const string TypedUnit = "";
    private const int FoodsInName = 3;

    private static readonly IReadOnlyDictionary<string, decimal> StepOf =
        DietFoods.All.ToDictionary(f => $"{f.NameAr} ({f.NameEn})", f => f.Serving.Step);

    /// <summary>A line in the coach's own words: no unit, and no calories counted.</summary>
    public static bool IsTyped(FoodItem food) => food.Unit == TypedUnit;

    /// <summary>
    /// The food made <paramref name="factor"/> times larger, in its own steps (a whole egg, a
    /// quarter loaf, 10 g). A line in the coach's own words has no amount to change.
    /// </summary>
    public static FoodItem Scale(FoodItem food, decimal factor)
    {
        if (factor == 1 || !HasAmount(food))
            return food with { };
        var step = Math.Min(food.Quantity, StepOf.GetValueOrDefault(food.Name, UsualStep(food.Unit)));
        var amount = Math.Max(step, Math.Round(food.Quantity * factor / step, MidpointRounding.AwayFromZero) * step);
        var share = amount / food.Quantity;
        return food with
        {
            Quantity = amount,
            Calories = Math.Round(food.Calories * share),
            Protein = Math.Round(food.Protein * share, 1),
            Carbs = Math.Round(food.Carbs * share, 1),
            Fat = Math.Round(food.Fat * share, 1)
        };
    }

    private static bool HasAmount(FoodItem food) => !IsTyped(food) && food.Quantity > 0;

    private static decimal UsualStep(string unit) => unit switch { "pc" => 1, "ml" => 50, _ => 10 };

    /// <summary>The meal with <paramref name="foods"/> on the plate: its totals, and its name if it told an amount that is no longer there.</summary>
    public static PlannedMeal Refill(PlannedMeal meal, IReadOnlyList<FoodItem> foods)
    {
        var sameAmounts = foods.Select(f => f.Quantity).SequenceEqual(meal.FoodItems.Select(f => f.Quantity));
        return meal with
        {
            Name = sameAmounts ? meal.Name : WithoutAmount(meal.Name, ArabicNames(foods)),
            Description = sameAmounts || meal.Description is null ? meal.Description : WithoutAmount(meal.Description, EnglishNames(foods)),
            FoodItems = foods,
            TotalCalories = foods.Sum(f => f.Calories),
            TotalProtein = foods.Sum(f => f.Protein),
            TotalCarbs = foods.Sum(f => f.Carbs),
            TotalFat = foods.Sum(f => f.Fat)
        };
    }

    /// <summary>"العشا: ٤ بيضات" → "العشا: بيض مسلوق"; a name with no number in it is kept.</summary>
    private static string WithoutAmount(string name, string foods)
    {
        if (!name.Any(char.IsDigit))
            return name;
        var colon = name.IndexOf(": ", StringComparison.Ordinal);
        return colon < 0 ? foods : $"{name[..colon]}: {foods}";
    }

    /// <summary>As the coach's app names a meal: "رز وفول وسلطة و1 كمان".</summary>
    private static string ArabicNames(IReadOnlyList<FoodItem> foods) =>
        string.Join(" و", foods.Take(FoodsInName).Select(f => Split(f.Name).Arabic)) + (foods.Count > FoodsInName ? $" و{foods.Count - FoodsInName} كمان" : "");

    private static string EnglishNames(IReadOnlyList<FoodItem> foods) =>
        string.Join(", ", foods.Take(FoodsInName).Select(f => Split(f.Name).English)) + (foods.Count > FoodsInName ? $" +{foods.Count - FoodsInName}" : "");

    /// <summary>"رز مطبوخ (Cooked rice)" → both names; the coach's own words are the same in both.</summary>
    private static (string Arabic, string English) Split(string name)
    {
        var open = name.IndexOf(" (", StringComparison.Ordinal);
        return open < 0 || !name.EndsWith(')') ? (name, name) : (name[..open], name[(open + 2)..^1]);
    }
}
