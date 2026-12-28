using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Domain.DomainEvents;
using GymApp.Modules.Progress.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Progress.Application.DomainEventHandlers;

/// <summary>The coach the member trains with hears of the new goal: what they expected may no longer fit.</summary>
internal sealed class MemberChangedGoalDomainEventHandler : INotificationHandler<MemberChangedGoalDomainEvent>
{
    private readonly ITrainerAssignmentLookup _assignments;
    private readonly IIntegrationEventPublisher _integrationEvents;
    private readonly IProgressUnitOfWork _unitOfWork;

    public MemberChangedGoalDomainEventHandler(
        ITrainerAssignmentLookup assignments, IIntegrationEventPublisher integrationEvents, IProgressUnitOfWork unitOfWork)
    {
        _assignments = assignments;
        _integrationEvents = integrationEvents;
        _unitOfWork = unitOfWork;
    }

    public async Task Handle(MemberChangedGoalDomainEvent e, CancellationToken cancellationToken)
    {
        var coaches = await _assignments.GetAssignedTrainersAsync(e.MemberId, new[] { e.GymId }, cancellationToken);
        if (!coaches.TryGetValue(e.GymId, out var coachId))
            return;

        _integrationEvents.Enqueue(new MemberChangedGoalIntegrationEvent(e.GymId, e.MemberId, coachId));
        await _unitOfWork.SaveChangesAsync(cancellationToken);
    }
}
