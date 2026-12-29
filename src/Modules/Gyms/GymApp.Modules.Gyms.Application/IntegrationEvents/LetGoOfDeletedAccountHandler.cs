using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Gyms.Application.IntegrationEvents;

/// <summary>
/// Someone deleted the account: the gym is told, and lets go of them once nothing is open. They used
/// to stay a client: the coach could go on recording sessions for them, and nobody was told.
/// </summary>
internal sealed class LetGoOfDeletedAccountHandler : INotificationHandler<AccountDeletionRequestedIntegrationEvent>
{
    private readonly DeletedAccountOnTheRoster _roster;
    private readonly IGymsUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _notices;

    public LetGoOfDeletedAccountHandler(
        DeletedAccountOnTheRoster roster, IGymsUnitOfWork unitOfWork, IIntegrationEventPublisher notices)
    {
        _roster = roster;
        _unitOfWork = unitOfWork;
        _notices = notices;
    }

    public async Task Handle(AccountDeletionRequestedIntegrationEvent e, CancellationToken cancellationToken)
    {
        foreach (var gymId in e.MemberOf ?? Array.Empty<Guid>())
            await TellAsync(gymId, e.UserId, cancellationToken);
    }

    private async Task TellAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken)
    {
        if (await _roster.LeaveUnlessSomethingIsOpenAsync(gymId, memberId, cancellationToken) is not { } stays)
            return;

        _notices.Enqueue(new MemberDeletedAccountIntegrationEvent(gymId, memberId) { StaysOnTheList = stays });
        await _unitOfWork.SaveChangesAsync(cancellationToken);
    }
}
