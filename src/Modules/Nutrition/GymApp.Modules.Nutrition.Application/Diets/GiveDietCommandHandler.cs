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
        var target = request.Target;
        var plan = MealPlan.Create(request.Coach.TrainerId, request.Coach.GymId, new MealPlanDetails
        {
            Name = diet.Text.NameAr,
            Description = diet.Text.NameEn,
            DailyCalorieTarget = target.Calories,
            MacroTargets = new MacroTargets(target.ProteinGrams, target.CarbsGrams, target.FatGrams)
        }, isTemplate: false);
        foreach (var day in diet.ScaleTo(target.Calories))
            plan.AddDay(MealPlanDay.Create(plan.Id, day.DayOfWeek, day.Meals.Select(Copy), day.Alternatives.Select(Copy)));
        return plan;
    }

    /// <summary>
    /// Days A repeat through the week; EF tracks owned meals by reference, so each day gets its
    /// own copies (a shared instance would be saved on one day only).
    /// </summary>
    private static PlannedMeal Copy(PlannedMeal meal) =>
        meal with { FoodItems = meal.FoodItems.Select(f => f with { }).ToList() };
}
