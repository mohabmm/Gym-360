using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Gamification.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

internal sealed class CoachOfTheMonthSelectedIntegrationEventHandler : INotificationHandler<CoachOfTheMonthSelectedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public CoachOfTheMonthSelectedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(CoachOfTheMonthSelectedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        // Notifications of disabled features never run for that gym.
        if (!await _featureFlags.IsEnabledAsync(notification.GymId, FeatureKeys.CoachLeaderboard, cancellationToken))
            return;

        await _notifier.SendAsync(
            new PtNotification(
                notification.GymId,
                new[] { notification.TrainerId },
                NotificationType.CoachOfTheMonth,
                NotificationTexts.CoachOfTheMonth(notification.Month, notification.Year),
                new Dictionary<string, string>
                {
                    ["trainerId"] = notification.TrainerId.ToString(),
                    ["gymId"] = notification.GymId.ToString(),
                    ["month"] = notification.Month.ToString(),
                    ["year"] = notification.Year.ToString(),
                }),
            cancellationToken);
    }
}
