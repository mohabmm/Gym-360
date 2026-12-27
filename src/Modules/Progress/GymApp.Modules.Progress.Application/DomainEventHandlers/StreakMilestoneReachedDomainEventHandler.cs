using GymApp.Common.Application.Messaging;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Domain.DomainEvents;
using GymApp.Modules.Progress.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Progress.Application.DomainEventHandlers;

/// <summary>Tells the other modules about a streak milestone: Communication congratulates the member.</summary>
internal sealed class StreakMilestoneReachedDomainEventHandler : INotificationHandler<StreakMilestoneReachedDomainEvent>
{
    private readonly IIntegrationEventPublisher _integrationEvents;
    private readonly IProgressUnitOfWork _unitOfWork;

    public StreakMilestoneReachedDomainEventHandler(IIntegrationEventPublisher integrationEvents, IProgressUnitOfWork unitOfWork)
    {
        _integrationEvents = integrationEvents;
        _unitOfWork = unitOfWork;
    }

    public async Task Handle(StreakMilestoneReachedDomainEvent reached, CancellationToken cancellationToken)
    {
        _integrationEvents.Enqueue(new StreakMilestoneReachedIntegrationEvent(
            reached.UserId, reached.GymId, reached.StreakType, reached.MilestoneDay));
        await _unitOfWork.SaveChangesAsync(cancellationToken);
    }
}
