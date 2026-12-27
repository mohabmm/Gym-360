using GymApp.Modules.Nutrition.Domain.Enums;

namespace GymApp.Modules.Nutrition.Domain.ValueObjects;

public sealed record PlannedMeal
{
    // Public parameterless constructor (via init-only properties) is also used by
    // EF Core JSON deserialization, so copy-constructor detection never kicks in.
    public MealType MealType { get; init; }
    public string Name { get; init; } = string.Empty;
    public string? Description { get; init; }

    /// <summary>The coach's note on this meal ("بعد التمرين بساعة"); null when there is none.</summary>
    public string? Note { get; init; }

    // A list, not an empty array: reading a plan back to change it adds the foods to it one by one.
    public IReadOnlyList<FoodItem> FoodItems { get; init; } = new List<FoodItem>();
    public decimal TotalCalories { get; init; }
    public decimal TotalProtein { get; init; }
    public decimal TotalCarbs { get; init; }
    public decimal TotalFat { get; init; }
}
