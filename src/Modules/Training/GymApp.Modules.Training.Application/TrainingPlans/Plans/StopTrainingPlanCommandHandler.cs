using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Training.Application.Abstractions;
using GymApp.Modules.Training.Domain.Errors;
using GymApp.Modules.Training.Domain.Repositories;

namespace GymApp.Modules.Training.Application.TrainingPlans.Plans;

internal sealed class StopTrainingPlanCommandHandler : ICommandHandler<StopTrainingPlanCommand, Guid>
{
    private readonly PlanAccess _access;
    private readonly ITrainingPlanRepository _plans;
    private readonly ITrainingUnitOfWork _unitOfWork;

    public StopTrainingPlanCommandHandler(PlanAccess access, ITrainingPlanRepository plans, ITrainingUnitOfWork unitOfWork)
    {
        _access = access;
        _plans = plans;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<Guid>> Handle(StopTrainingPlanCommand request, CancellationToken cancellationToken)
    {
        var enabled = await _access.EnsureEnabledAsync(request.Actor.GymId, cancellationToken);
        if (enabled.IsFailure)
            return Result.Failure<Guid>(enabled.Error);
        var plan = await _plans.GetByIdAsync(request.Actor.GymId, request.PlanId, cancellationToken);
        if (plan is null)
            return Result.Failure<Guid>(TrainingPlanErrors.PlanNotFound);
        if (!await _access.CanManageAsync(request.Actor, plan, cancellationToken))
            return PlanAccess.Forbidden<Guid>();

        // Stopped already (a second tap, another phone) is stopped.
        plan.Cancel();
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(plan.Id);
    }
}
