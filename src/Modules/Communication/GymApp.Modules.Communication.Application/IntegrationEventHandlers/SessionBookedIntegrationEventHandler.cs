using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

internal sealed class SessionBookedIntegrationEventHandler : INotificationHandler<SessionBookedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public SessionBookedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(SessionBookedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        // Notifications of disabled features never run for that gym.
        if (!await _featureFlags.IsEnabledAsync(notification.GymId, FeatureKeys.SchedulingBooking, cancellationToken))
            return;

        await _notifier.SendAsync(
            new PtNotification(
                notification.GymId,
                new[] { notification.TrainerId },
                NotificationType.SessionReminder,
                NotificationTexts.SessionBooked(notification.ScheduledAt),
                new Dictionary<string, string>
                {
                    ["sessionId"] = notification.SessionId.ToString(),
                    ["memberId"] = notification.MemberId.ToString(),
                    ["gymId"] = notification.GymId.ToString(),
                    ["scheduledAt"] = notification.ScheduledAt.ToString("O"),
                }),
            cancellationToken);
    }
}
