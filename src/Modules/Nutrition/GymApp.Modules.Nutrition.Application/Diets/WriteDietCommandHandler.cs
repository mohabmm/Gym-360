using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Application.Mappers;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Enums;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// The coach writes a client's diet meal by meal, or changes the one they follow: every food with
/// its amount, an optional swap and note per meal, on the days they chose. The meal's totals are
/// added up here from its foods.
/// </summary>
internal sealed class WriteDietCommandHandler
    : ICommandHandler<WriteDietCommand, MealPlanDetailDto>,
      IQueryHandler<ListDietFoodsQuery, IReadOnlyList<DietFoodDto>>
{
    private static readonly IReadOnlyList<DietFoodDto> Foods = DietFoods.All.Select(ToDto).ToList();

    private readonly DietAccess _access;
    private readonly DietGiver _giver;

    public WriteDietCommandHandler(DietAccess access, DietGiver giver)
    {
        _access = access;
        _giver = giver;
    }

    public async Task<Result<MealPlanDetailDto>> Handle(WriteDietCommand request, CancellationToken cancellationToken)
    {
        var allowed = await _access.EnsureCoachOfAsync(request.Coach, request.ClientId, cancellationToken);
        return allowed.IsFailure
            ? Result.Failure<MealPlanDetailDto>(allowed.Error)
            : await _giver.GiveAsync(Build(request.Coach, request.Diet), request.ClientId, request.Diet.IsEdit, cancellationToken);
    }

    public async Task<Result<IReadOnlyList<DietFoodDto>>> Handle(ListDietFoodsQuery request, CancellationToken cancellationToken)
    {
        var enabled = await _access.EnsureMealPlansAsync(request.GymId, cancellationToken);
        return enabled.IsFailure
            ? Result.Failure<IReadOnlyList<DietFoodDto>>(enabled.Error)
            : Result.Success(Foods);
    }

    private static MealPlan Build(DietCoach coach, WrittenDietInput diet)
    {
        var target = diet.Target ?? new DietTargetInput(0, 0, 0, 0);
        var plan = MealPlan.Create(coach.TrainerId, coach.GymId, new MealPlanDetails
        {
            Name = diet.Name.Trim(),
            Description = diet.NameEn,
            DailyCalorieTarget = target.Calories,
            MacroTargets = new MacroTargets(target.ProteinGrams, target.CarbsGrams, target.FatGrams)
        }, isTemplate: false);
        foreach (var day in diet.Days)
            plan.AddDay(MealPlanDay.Create(plan.Id, day.DayOfWeek, day.Meals.Select(ToMeal), SwapsOf(day)));
        return plan;
    }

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

    private static DietFoodDto ToDto(DietFood f) => new(
        f.NameAr, f.NameEn, f.Serving.Unit, f.Serving.Per, f.Serving.Step, f.Usual,
        f.Macros.Calories, f.Macros.Protein, f.Macros.Carbs, f.Macros.Fat);
}
