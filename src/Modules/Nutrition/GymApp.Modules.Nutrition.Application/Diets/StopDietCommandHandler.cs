using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Domain.Diet;
using GymApp.Modules.Nutrition.Domain.Repositories;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// The coach stops the diet a client follows, with none in its place: it was sent to the wrong client,
/// or its time is over. What they ate and ticked stays in their food log. No notification.
/// </summary>
public sealed record StopDietCommand(DietCoach Coach, Guid ClientId) : ICommand<Guid>;

internal sealed class StopDietCommandHandler : ICommandHandler<StopDietCommand, Guid>
{
    private readonly DietAccess _access;
    private readonly IMealPlanRepository _plans;
    private readonly INutritionUnitOfWork _unitOfWork;

    public StopDietCommandHandler(DietAccess access, IMealPlanRepository plans, INutritionUnitOfWork unitOfWork)
    {
        _access = access;
        _plans = plans;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<Guid>> Handle(StopDietCommand request, CancellationToken cancellationToken)
    {
        var allowed = await _access.EnsureCoachOfAsync(request.Coach, request.ClientId, cancellationToken);
        if (allowed.IsFailure)
            return Result.Failure<Guid>(allowed.Error);
        var current = await _plans.GetCurrentForClientAsync(new GymClient(request.ClientId, request.Coach.GymId), cancellationToken);
        var plan = current is null ? null : await _plans.GetByIdAsync(current.Id, cancellationToken);
        if (plan is null)
            return Result.Failure<Guid>(DietErrors.NoPlan);

        plan.Stop();
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(plan.Id);
    }
}
