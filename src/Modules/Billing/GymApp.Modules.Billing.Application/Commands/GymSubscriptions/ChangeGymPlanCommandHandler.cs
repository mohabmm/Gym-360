using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Application.Abstractions;

namespace GymApp.Modules.Billing.Application.Commands.GymSubscriptions;

internal sealed class ChangeGymPlanCommandHandler : ICommandHandler<ChangeGymPlanCommand>
{
    internal const string PlanChanged = "PlanChanged";

    private readonly IGymSubscriptionRepository _subscriptionRepository;
    private readonly ISubscriptionPlanRepository _planRepository;
    private readonly IPlanChangeLogRepository _changeLogRepository;
    private readonly IBillingUnitOfWork _unitOfWork;
    private readonly ICacheService _cacheService;

    public ChangeGymPlanCommandHandler(
        IGymSubscriptionRepository subscriptionRepository,
        ISubscriptionPlanRepository planRepository,
        IPlanChangeLogRepository changeLogRepository,
        IBillingUnitOfWork unitOfWork,
        ICacheService cacheService)
    {
        _subscriptionRepository = subscriptionRepository;
        _planRepository = planRepository;
        _changeLogRepository = changeLogRepository;
        _unitOfWork = unitOfWork;
        _cacheService = cacheService;
    }

    public async Task<Result> Handle(ChangeGymPlanCommand request, CancellationToken cancellationToken)
    {
        var subscription = await _subscriptionRepository.GetByGymIdAsync(request.GymId, cancellationToken);

        if (subscription is null)
        {
            return Result.Failure(BillingErrors.SubscriptionNotFound);
        }

        var newPlan = await _planRepository.GetByIdAsync(request.PlanId, cancellationToken);

        if (newPlan is null)
        {
            return Result.Failure(BillingErrors.PlanNotFound);
        }

        if (!newPlan.IsActive)
        {
            return Result.Failure(BillingErrors.PlanNotActive);
        }

        var oldPlanId = subscription.PlanId;
        subscription.ChangePlan(request.PlanId);
        _subscriptionRepository.Update(subscription);

        var log = PlanChangeLog.Create(new PlanChangeLogDetails
        {
            ChangeType = PlanChanged,
            ChangedBy = request.ChangedBy,
            GymId = request.GymId,
            EntityType = "GymSubscription",
            EntityId = subscription.Id,
            OldValue = oldPlanId.ToString(),
            NewValue = request.PlanId.ToString(),
            Reason = request.Reason
        });

        await _changeLogRepository.AddAsync(log, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        // The new plan's limits count from now, not when the cached ones run out.
        await _cacheService.RemoveAsync(GymPlanCache.KeyFor(request.GymId), cancellationToken);

        return Result.Success();
    }
}
