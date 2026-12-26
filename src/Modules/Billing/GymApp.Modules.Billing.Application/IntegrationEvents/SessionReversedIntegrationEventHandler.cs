using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Billing.Application.IntegrationEvents;

/// <summary>
/// The desk reversed a session the trainee disputed: the session did not happen. Give it back to
/// the package it was counted against (idempotent, SessionPackage.RestoreSession) and remove the
/// coach's earnings for it, which used to stay and pay the coach for a session that was undone.
/// </summary>
internal sealed class SessionReversedIntegrationEventHandler : INotificationHandler<SessionReversedIntegrationEvent>
{
    private readonly ISessionPackageRepository _packageRepository;
    private readonly ITrainerEarningsRepository _earningsRepository;
    private readonly IBillingUnitOfWork _unitOfWork;

    public SessionReversedIntegrationEventHandler(
        ISessionPackageRepository packageRepository,
        ITrainerEarningsRepository earningsRepository,
        IBillingUnitOfWork unitOfWork)
    {
        _packageRepository = packageRepository;
        _earningsRepository = earningsRepository;
        _unitOfWork = unitOfWork;
    }

    public async Task Handle(SessionReversedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        var session = new PackageSessionRef(notification.GymId, notification.SessionId);

        var package = await _packageRepository.FindByUsageSessionAsync(session, cancellationToken);
        if (package is not null)
        {
            package.RestoreSession(notification.SessionId);
            _packageRepository.Update(package);
        }

        await _earningsRepository.RemoveForSessionAsync(session, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
    }
}
