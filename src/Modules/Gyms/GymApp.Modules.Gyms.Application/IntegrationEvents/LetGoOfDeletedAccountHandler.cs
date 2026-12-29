using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Gyms.Application.IntegrationEvents;

/// <summary>
/// Someone who deleted the account leaves the gym's list, like a member the desk takes off it. They
/// used to stay a client: the coach could go on recording sessions for them, and nobody was told.
/// </summary>
internal sealed class LetGoOfDeletedAccountHandler : INotificationHandler<AccountDeletionRequestedIntegrationEvent>
{
    private readonly IGymRepository _gyms;
    private readonly IGymsUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _notices;

    public LetGoOfDeletedAccountHandler(IGymRepository gyms, IGymsUnitOfWork unitOfWork, IIntegrationEventPublisher notices)
    {
        _gyms = gyms;
        _unitOfWork = unitOfWork;
        _notices = notices;
    }

    public async Task Handle(AccountDeletionRequestedIntegrationEvent e, CancellationToken cancellationToken)
    {
        foreach (var gymId in e.MemberOf ?? Array.Empty<Guid>())
            await LeaveAsync(gymId, e.UserId, cancellationToken);
    }

    private async Task LeaveAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken)
    {
        var gym = await _gyms.GetByIdAsync(gymId, cancellationToken);
        if (gym is null || gym.RemoveMember(new MemberId(memberId)).IsFailure)
            return;

        _gyms.Update(gym);
        _notices.Enqueue(new MemberDeletedAccountIntegrationEvent(gymId, memberId));
        await _unitOfWork.SaveChangesAsync(cancellationToken);
    }
}
