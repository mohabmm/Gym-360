using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;
using GymApp.Modules.Billing.Application.Abstractions;

namespace GymApp.Modules.Billing.Application.IntegrationEvents;

internal sealed class SessionCompletedIntegrationEventHandler : INotificationHandler<SessionCompletedIntegrationEvent>
{
    private readonly ISessionPackageRepository _packageRepository;
    private readonly ITrainerEarningsRepository _earningsRepository;
    private readonly IBillingUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _integrationEvents;

    public SessionCompletedIntegrationEventHandler(
        ISessionPackageRepository packageRepository,
        ITrainerEarningsRepository earningsRepository,
        IBillingUnitOfWork unitOfWork,
        IIntegrationEventPublisher integrationEvents)
    {
        _integrationEvents = integrationEvents;
        _packageRepository = packageRepository;
        _earningsRepository = earningsRepository;
        _unitOfWork = unitOfWork;
    }

    public async Task Handle(SessionCompletedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        if (await IsAlreadySettledAsync(notification, cancellationToken))
            return;

        await DeductFromPackageAsync(notification, cancellationToken);
        await RecordEarningsAsync(notification, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
    }

    /// <summary>
    /// At-least-once delivery may run "completed" again for a session a package already counted.
    /// SessionPackage.UseSession only guards the package it is called on, so a re-run after that
    /// package was used up took a session off the member's next package, and a re-run after the
    /// desk reversed the session paid the coach again (the reversal removes the earnings, so the
    /// earnings check below no longer sees them). Any usage row for the session, the reversal's
    /// own row included, means this event was settled before: nothing is deducted or paid again.
    /// </summary>
    private async Task<bool> IsAlreadySettledAsync(
        SessionCompletedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        var countedBy = await _packageRepository.FindByUsageSessionAsync(
            new PackageSessionRef(notification.GymId, notification.SessionId), cancellationToken);
        return countedBy is not null;
    }

    private async Task DeductFromPackageAsync(
        SessionCompletedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        var package = await _packageRepository.GetActiveByMemberAndTrainerAsync(
            new PackageParticipants(notification.GymId, notification.MemberId, notification.TrainerId),
            cancellationToken);

        if (package is not { Status: PackageStatus.Active })
            return;

        package.UseSession(notification.SessionId);
        _packageRepository.Update(package);
        PackageMilestonePublisher.Enqueue(_integrationEvents, package);
    }

    /// <summary>
    /// Pays the coach the configured per-session rate, once: a re-run for a session no package
    /// counted (the member had none) must not pay twice either.
    /// </summary>
    private async Task RecordEarningsAsync(
        SessionCompletedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        var rate = await _earningsRepository.GetTrainerRateAsync(
            notification.GymId,
            notification.TrainerId,
            cancellationToken);
        if (rate is null || await IsAlreadyPaidAsync(notification, cancellationToken))
            return;

        var earningsRecord = TrainerEarningsRecord.Create(new TrainerEarningsDetails
        {
            GymId = notification.GymId,
            TrainerId = notification.TrainerId,
            SessionId = notification.SessionId,
            MemberId = notification.MemberId,
            RateApplied = rate.Value
        });

        await _earningsRepository.AddAsync(earningsRecord, cancellationToken);
    }

    private Task<bool> IsAlreadyPaidAsync(
        SessionCompletedIntegrationEvent notification, CancellationToken cancellationToken) =>
        _earningsRepository.ExistsForSessionAsync(
            notification.GymId,
            notification.TrainerId,
            notification.SessionId,
            cancellationToken);
}
