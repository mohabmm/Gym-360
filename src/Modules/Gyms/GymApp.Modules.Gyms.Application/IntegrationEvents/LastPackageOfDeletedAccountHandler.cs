using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Identity.Shared;
using MediatR;

namespace GymApp.Modules.Gyms.Application.IntegrationEvents;

/// <summary>The last package closed, or the last money came in: a member who deleted the account now leaves the list.</summary>
internal sealed class LastPackageOfDeletedAccountHandler
    : INotificationHandler<PackageClosedIntegrationEvent>, INotificationHandler<PaymentReceivedIntegrationEvent>
{
    private readonly DeletedAccountOnTheRoster _roster;
    private readonly IUserProfileLookup _people;
    private readonly IGymsUnitOfWork _unitOfWork;

    public LastPackageOfDeletedAccountHandler(
        DeletedAccountOnTheRoster roster, IUserProfileLookup people, IGymsUnitOfWork unitOfWork)
    {
        _roster = roster;
        _people = people;
        _unitOfWork = unitOfWork;
    }

    public Task Handle(PackageClosedIntegrationEvent e, CancellationToken cancellationToken) =>
        LeaveIfDeletedAsync(e.GymId, e.MemberId, cancellationToken);

    public Task Handle(PaymentReceivedIntegrationEvent e, CancellationToken cancellationToken) =>
        LeaveIfDeletedAsync(e.GymId, e.MemberId, cancellationToken);

    private async Task LeaveIfDeletedAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken)
    {
        var person = await _people.GetProfileAsync(memberId, cancellationToken);
        if (person is not { IsDeleted: true })
            return;

        if (await _roster.LeaveUnlessSomethingIsOpenAsync(gymId, memberId, cancellationToken) is false)
            await _unitOfWork.SaveChangesAsync(cancellationToken);
    }
}
