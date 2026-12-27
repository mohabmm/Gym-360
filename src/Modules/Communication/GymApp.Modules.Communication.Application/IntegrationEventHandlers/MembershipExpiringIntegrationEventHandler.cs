using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Billing.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

internal sealed class MembershipExpiringIntegrationEventHandler : INotificationHandler<MembershipExpiringIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public MembershipExpiringIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(MembershipExpiringIntegrationEvent notification, CancellationToken cancellationToken)
    {
        // Notifications of disabled features never run for that gym.
        if (!await _featureFlags.IsEnabledAsync(notification.GymId, FeatureKeys.GymMemberships, cancellationToken))
            return;

        await _notifier.SendAsync(
            new PtNotification(
                notification.GymId,
                new[] { notification.MemberId },
                NotificationType.MembershipExpiry,
                NotificationTexts.MembershipExpiring(notification.ExpiresAt),
                new Dictionary<string, string>
                {
                    ["gymId"] = notification.GymId.ToString(),
                    ["expiresAt"] = notification.ExpiresAt.ToString("O"),
                }),
            cancellationToken);
    }
}
