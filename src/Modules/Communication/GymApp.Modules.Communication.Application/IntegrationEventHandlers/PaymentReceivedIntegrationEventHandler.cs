using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>Tells the member that the gym received their money. Nobody else gets it.</summary>
internal sealed class PaymentReceivedIntegrationEventHandler : INotificationHandler<PaymentReceivedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public PaymentReceivedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(PaymentReceivedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        // Notifications of disabled features never run for that gym.
        if (!await _featureFlags.IsEnabledAsync(notification.GymId, FeatureKeys.GymFinance, cancellationToken))
            return;

        await _notifier.SendAsync(
            new PtNotification(
                notification.GymId,
                new[] { notification.MemberId },
                NotificationType.PaymentReceived,
                NotificationTexts.PaymentReceived(notification.Amount),
                new Dictionary<string, string>
                {
                    ["type"] = "payment_recorded",
                    ["route"] = MemberScreens.Packages,
                    ["paymentId"] = notification.PaymentId.ToString(),
                    ["gymId"] = notification.GymId.ToString(),
                    ["amount"] = notification.Amount.ToString("F2", System.Globalization.CultureInfo.InvariantCulture),
                }),
            cancellationToken);
    }
}
