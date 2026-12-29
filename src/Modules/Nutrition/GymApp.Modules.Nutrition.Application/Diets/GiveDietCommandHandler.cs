using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Domain.Diet;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// The coach gives a client a ready diet scaled to their target: a new meal plan of 7 days is
/// made for the client (the newest plan is the one the member sees) and the member is notified.
/// </summary>
internal sealed class GiveDietCommandHandler : ICommandHandler<GiveDietCommand, MealPlanDetailDto>
{
    private readonly DietAccess _access;
    private readonly DietGiver _giver;

    public GiveDietCommandHandler(DietAccess access, DietGiver giver)
    {
        _access = access;
        _giver = giver;
    }

    public async Task<Result<MealPlanDetailDto>> Handle(GiveDietCommand request, CancellationToken cancellationToken)
    {
        var allowed = await _access.EnsureCoachOfAsync(request.Coach, request.ClientId, cancellationToken);
        if (allowed.IsFailure)
            return Result.Failure<MealPlanDetailDto>(allowed.Error);
        var diet = ReadyDietCatalog.Find(request.DietKey);
        if (diet is null)
            return Result.Failure<MealPlanDetailDto>(DietErrors.DietNotFound);
        if (!DietCatalogQueryHandler.IsValidCalories(request.Target.Calories))
            return Result.Failure<MealPlanDetailDto>(DietErrors.InvalidTarget);

        return await _giver.GiveAsync(Build(request, diet), request.ClientId, isEdit: false, cancellationToken);
    }

    private static MealPlan Build(GiveDietCommand request, ReadyDiet diet)
    {
        var week = diet.ScaleTo(request.Target.Calories);
        var plan = MealPlan.Create(request.Coach.TrainerId, request.Coach.GymId, new MealPlanDetails
        {
            Name = diet.Text.NameAr,
            Description = diet.Text.NameEn,
            DailyCalorieTarget = request.Target.Calories,
            MacroTargets = InADayOf(week)
        }, isTemplate: false);
        foreach (var day in week)
            plan.AddDay(MealPlanDay.Create(plan.Id, day.DayOfWeek, day.Meals.Select(Copy), day.Alternatives.Select(Copy)));
        return plan;
    }

    /// <summary>
    /// What this diet gives on an average day. The calculator's grams are another thing: a client who
    /// ate all of it was told every day that 36 g of protein were missing.
    /// </summary>
    private static MacroTargets InADayOf(IReadOnlyList<ScaledDietDay> week)
    {
        decimal Average(Func<PlannedMeal, decimal> grams) => Math.Round(week.Average(day => day.Meals.Sum(grams)));
        return new(Average(m => m.TotalProtein), Average(m => m.TotalCarbs), Average(m => m.TotalFat));
    }

    /// <summary>
    /// Days A repeat through the week; EF tracks owned meals by reference, so each day gets its
    /// own copies (a shared instance would be saved on one day only).
    /// </summary>
    private static PlannedMeal Copy(PlannedMeal meal) =>
        meal with { FoodItems = meal.FoodItems.Select(f => f with { }).ToList() };
}
