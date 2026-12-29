using GymApp.Common.Application.Messaging;
using GymApp.Modules.Identity.IntegrationEvents;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Repositories;
using MediatR;
using Microsoft.Extensions.Logging;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Modules.Scheduling.Application.IntegrationEvents;

internal sealed class AccountDeletionRequestedIntegrationEventHandler
    : INotificationHandler<AccountDeletionRequestedIntegrationEvent>
{
    private readonly ISessionRepository _sessionRepository;
    private readonly ISchedulingUnitOfWork _unitOfWork;
    private readonly ILogger<AccountDeletionRequestedIntegrationEventHandler> _logger;

    public AccountDeletionRequestedIntegrationEventHandler(
        ISessionRepository sessionRepository,
        ISchedulingUnitOfWork unitOfWork,
        ILogger<AccountDeletionRequestedIntegrationEventHandler> logger)
    {
        _sessionRepository = sessionRepository;
        _unitOfWork = unitOfWork;
        _logger = logger;
    }

    public async Task Handle(AccountDeletionRequestedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        _logger.LogInformation(
            "Processing account deletion for user {UserId} in Scheduling module",
            notification.UserId);

        var cancelledCount = await SameMoment.RunAsync(() => CancelComingSessionsAsync(notification.UserId, cancellationToken));

        _logger.LogInformation(
            "Cancelled {Count} upcoming sessions for user {UserId}",
            cancelledCount, notification.UserId);
    }

    private async Task<int> CancelComingSessionsAsync(Guid memberId, CancellationToken cancellationToken)
    {
        var cancellation = new SessionCancellation(
            Reason: "Account deletion requested", CancelledBy: memberId, IsLateCancellation: false);
        var cancelled = (await _sessionRepository.GetUpcomingByMemberAsync(memberId, cancellationToken))
            .Where(s => s.Status is SessionStatus.Pending or SessionStatus.Confirmed)
            .Where(s => s.Cancel(cancellation).IsSuccess)
            .ToList();

        cancelled.ForEach(_sessionRepository.Update);
        if (cancelled.Count > 0)
            await _unitOfWork.SaveChangesAsync(cancellationToken);
        return cancelled.Count;
    }
}
