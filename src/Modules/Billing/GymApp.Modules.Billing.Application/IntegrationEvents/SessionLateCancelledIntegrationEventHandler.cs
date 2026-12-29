using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Billing.Application.IntegrationEvents;

internal sealed class SessionLateCancelledIntegrationEventHandler
    : INotificationHandler<SessionLateCancelledIntegrationEvent>
{
    private readonly ISessionPackageRepository _packageRepository;
    private readonly ITrainerEarningsRepository _earningsRepository;
    private readonly IFeatureFlagService _settings;
    private readonly IBillingUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _integrationEvents;

    public SessionLateCancelledIntegrationEventHandler(
        ISessionPackageRepository packageRepository,
        ITrainerEarningsRepository earningsRepository,
        IFeatureFlagService settings,
        IBillingUnitOfWork unitOfWork,
        IIntegrationEventPublisher integrationEvents)
    {
        _integrationEvents = integrationEvents;
        _packageRepository = packageRepository;
        _earningsRepository = earningsRepository;
        _settings = settings;
        _unitOfWork = unitOfWork;
    }

    public async Task Handle(SessionLateCancelledIntegrationEvent notification, CancellationToken cancellationToken)
    {
        if (await IsAlreadyCountedAsync(notification, cancellationToken))
            return;

        // The coach is paid out of the session the member lost: nothing lost, nothing to pay.
        if (!await DeductFromPackageAsync(notification, cancellationToken))
            return;

        await PayCoachIfGymDoesAsync(notification, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
    }

    /// <summary>
    /// Founder decision Q5 (as changed on 27 December 2026): the coach earns nothing for a late
    /// cancel, unless the gym has pt.late_cancel_pays_coach on and the member lost a session for it.
    /// </summary>
    private async Task PayCoachIfGymDoesAsync(
        SessionLateCancelledIntegrationEvent notification, CancellationToken cancellationToken)
    {
        if (!await _settings.IsEnabledAsync(notification.GymId, FeatureKeys.PtLateCancelPaysCoach, cancellationToken))
            return;

        await _earningsRepository.RecordOnceAsync(
            new EarnedSession(
                new PackageParticipants(notification.GymId, notification.MemberId, notification.TrainerId),
                notification.SessionId,
                notification.BookedFor),
            cancellationToken);
    }

    /// <summary>False when the member has no active package with this coach to take a session from.</summary>
    private async Task<bool> DeductFromPackageAsync(
        SessionLateCancelledIntegrationEvent notification, CancellationToken cancellationToken)
    {
        var package = await _packageRepository.GetActiveByMemberAndTrainerAsync(
            new PackageParticipants(notification.GymId, notification.MemberId, notification.TrainerId),
            cancellationToken);

        if (package is not { Status: PackageStatus.Active })
            return false;

        package.RecordLateCancelUsage(notification.SessionId, notification.TrainerId);
        _packageRepository.Update(package);
        await _packageRepository.AnnounceAsync(package, _integrationEvents, cancellationToken);
        return true;
    }

    /// <summary>
    /// The event can be delivered again. A package only guards the sessions it counted itself, so
    /// once that package was used up a repeat took a session off the member's next package.
    /// </summary>
    private async Task<bool> IsAlreadyCountedAsync(
        SessionLateCancelledIntegrationEvent notification, CancellationToken cancellationToken) =>
        await _packageRepository.FindByUsageSessionAsync(
            new PackageSessionRef(notification.GymId, notification.SessionId), cancellationToken) is not null;
}
