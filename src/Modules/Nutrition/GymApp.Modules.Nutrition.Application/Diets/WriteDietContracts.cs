using GymApp.Common.Application.Messaging;
using GymApp.Modules.Nutrition.Application.DTOs;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// A food the coach can pick while writing a plan: its macros for <paramref name="Per"/> units and
/// the <paramref name="Step"/> its amount moves by (a quarter loaf, a whole egg, 10 g).
/// <paramref name="Usual"/> is the amount it is added with.
/// </summary>
public sealed record DietFoodDto(
    string NameAr, string NameEn, string Unit, decimal Per, decimal Step, decimal Usual,
    decimal Calories, decimal Protein, decimal Carbs, decimal Fat);

/// <summary>What the client can eat instead of the meal.</summary>
public sealed record WrittenSwapInput(string Name, string? NameEn, List<FoodItemDto> Foods);

/// <summary>
/// One meal as the coach wrote it. A food from the list has its amount and calories; a line the
/// coach typed has only its text (quantity 1, no unit, 0 calories unless they gave them).
/// </summary>
public sealed record WrittenMealInput(
    string MealType, string Name, string? NameEn, List<FoodItemDto> Foods, WrittenSwapInput? Swap = null, string? Note = null);

public sealed record WrittenDayInput(DayOfWeek DayOfWeek, List<WrittenMealInput> Meals);

/// <summary>
/// The plan the coach wrote. <paramref name="Target"/> null = no calorie target.
/// <paramref name="IsEdit"/>: they changed the plan the client follows (only the notification differs).
/// </summary>
public sealed record WrittenDietInput(
    string Name, string? NameEn, DietTargetInput? Target, List<WrittenDayInput> Days, bool IsEdit = false);

public sealed record ListDietFoodsQuery(Guid GymId) : IQuery<IReadOnlyList<DietFoodDto>>;

public sealed record WriteDietCommand(DietCoach Coach, Guid ClientId, WrittenDietInput Diet) : ICommand<MealPlanDetailDto>;

/// <summary>Takes back a tick made by mistake: the meal leaves today's food log.</summary>
public sealed record UndoTodayMealCommand(Guid MemberId, Guid GymId, TodayMealRef Meal) : ICommand<TodayMealsDto>;
