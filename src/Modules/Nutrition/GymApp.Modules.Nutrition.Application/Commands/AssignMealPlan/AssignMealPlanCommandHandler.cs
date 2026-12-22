using GymApp.Modules.Billing.Shared;
using GymApp.Common.Application.Errors;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Domain.Diet;
using GymApp.Modules.Nutrition.Domain.Errors;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Application.Abstractions;

namespace GymApp.Modules.Nutrition.Application.Commands.AssignMealPlan;

internal sealed class AssignMealPlanCommandHandler : ICommandHandler<AssignMealPlanCommand>
{
    private readonly IMealPlanRepository _mealPlanRepository;
    private readonly IGymPlanService _gymPlanService;
    private readonly INutritionUnitOfWork _unitOfWork;
    private readonly ITrainerAssignmentLookup _assignments;

    public AssignMealPlanCommandHandler(
        IMealPlanRepository mealPlanRepository,
        IGymPlanService gymPlanService,
        INutritionUnitOfWork unitOfWork,
        ITrainerAssignmentLookup assignments)
    {
        _mealPlanRepository = mealPlanRepository;
        _gymPlanService = gymPlanService;
        _unitOfWork = unitOfWork;
        _assignments = assignments;
    }

    public async Task<Result> Handle(AssignMealPlanCommand request, CancellationToken cancellationToken)
    {
        var mealPlan = await _mealPlanRepository.GetByIdAsync(request.MealPlanId, cancellationToken);

        if (mealPlan is null)
            return Result.Failure(NutritionErrors.MealPlanNotFound(request.MealPlanId));

        // Only the coach who made the meal plan may hand it out.
        if (mealPlan.TrainerId != request.TrainerId)
            return Result.Failure(NutritionErrors.MealPlanForbidden);

        bool isEnabled = await _gymPlanService.IsFeatureEnabledAsync(
            mealPlan.GymId, "meal_plans", cancellationToken);

        if (!isEnabled)
        {
            return Result.Failure(PlanErrors.FeatureNotAvailable(
                "meal_plans",
                await _gymPlanService.GetPlanCodeAsync(mealPlan.GymId, cancellationToken),
                "Pro"));
        }

        // A coach hands a meal plan only to their own client (an active package with them), the
        // same rule giving a diet uses. Before, any member id was accepted.
        var clients = await _assignments.GetClientsForTrainerAsync(
            request.TrainerId, mealPlan.GymId, cancellationToken);
        if (!clients.Contains(request.ClientId))
            return Result.Failure(DietErrors.NotYourClient);

        var result = mealPlan.AssignToClient(request.ClientId);

        if (result.IsFailure)
            return result;

        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success();
    }
}
