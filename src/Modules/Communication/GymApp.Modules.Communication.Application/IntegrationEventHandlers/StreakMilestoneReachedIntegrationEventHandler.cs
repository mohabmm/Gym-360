using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Progress.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

internal sealed class StreakMilestoneReachedIntegrationEventHandler : INotificationHandler<StreakMilestoneReachedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public StreakMilestoneReachedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(StreakMilestoneReachedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        // Notifications of disabled features never run for that gym.
        if (!await _featureFlags.IsEnabledAsync(notification.GymId, FeatureKeys.GamificationStreaks, cancellationToken))
            return;

        await _notifier.SendAsync(
            new PtNotification(
                notification.GymId,
                new[] { notification.UserId },
                NotificationType.StreakMilestone,
                NotificationTexts.StreakMilestone(new ReachedStreak(notification.MilestoneDay, notification.StreakType)),
                new Dictionary<string, string>
                {
                    ["route"] = MemberScreens.Progress,
                    ["streakType"] = notification.StreakType,
                    ["milestoneDay"] = notification.MilestoneDay.ToString(),
                    ["gymId"] = notification.GymId.ToString(),
                }),
            cancellationToken);
    }
}
