using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Gamification.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

internal sealed class TrainerRatedIntegrationEventHandler : INotificationHandler<TrainerRatedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public TrainerRatedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(TrainerRatedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        // Notifications of disabled features never run for that gym.
        if (!await _featureFlags.IsEnabledAsync(notification.GymId, FeatureKeys.PtCoachRatings, cancellationToken))
            return;

        await _notifier.SendAsync(
            new PtNotification(
                notification.GymId,
                new[] { notification.TrainerId },
                NotificationType.TrainerFeedback,
                NotificationTexts.TrainerRated(notification.Stars),
                new Dictionary<string, string>
                {
                    ["trainerId"] = notification.TrainerId.ToString(),
                    ["gymId"] = notification.GymId.ToString(),
                    ["stars"] = notification.Stars.ToString(),
                }),
            cancellationToken);
    }
}
