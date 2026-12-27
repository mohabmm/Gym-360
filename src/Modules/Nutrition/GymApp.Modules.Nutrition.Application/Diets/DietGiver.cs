using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Application.Mappers;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.IntegrationEvents;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// Puts a plan the coach made in the client's hands: it becomes the plan they see (the newest one
/// is) and they are notified. An edit is a new plan too, so the days before it are still counted
/// against the meals the client had then.
/// </summary>
internal sealed class DietGiver
{
    private readonly IMealPlanRepository _plans;
    private readonly IIntegrationEventPublisher _events;
    private readonly INutritionUnitOfWork _unitOfWork;

    public DietGiver(IMealPlanRepository plans, IIntegrationEventPublisher events, INutritionUnitOfWork unitOfWork)
    {
        _plans = plans;
        _events = events;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<MealPlanDetailDto>> GiveAsync(MealPlan plan, Guid clientId, bool isEdit, CancellationToken cancellationToken)
    {
        var added = await AddAsync(plan, clientId, isEdit, cancellationToken);
        if (added.IsFailure)
            return Result.Failure<MealPlanDetailDto>(added.Error);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(NutritionMapper.ToMealPlanDetailDto(plan));
    }

    /// <summary>Gives several clients a plan of their own, saved together: all of them or none.</summary>
    public async Task<Result> GiveAllAsync(IReadOnlyDictionary<Guid, MealPlan> planOf, CancellationToken cancellationToken)
    {
        foreach (var (clientId, plan) in planOf)
        {
            var added = await AddAsync(plan, clientId, isEdit: false, cancellationToken);
            if (added.IsFailure)
                return added;
        }
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }

    private async Task<Result> AddAsync(MealPlan plan, Guid clientId, bool isEdit, CancellationToken cancellationToken)
    {
        var assigned = plan.AssignToClient(clientId);
        if (assigned.IsFailure)
            return assigned;
        await _plans.AddAsync(plan, cancellationToken);
        _events.Enqueue(new MealPlanAssignedIntegrationEvent(
            plan.Id, plan.GymId, plan.TrainerId, clientId, plan.Name, (int)plan.DailyCalorieTarget, isEdit));
        return Result.Success();
    }
}
