using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Identity.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>
/// Tells a member or a coach that reception gave them a new password. Only in the app's list: their
/// phones were just signed out, so they read it when they are back in.
/// </summary>
internal sealed class FirstPasswordGivenIntegrationEventHandler : INotificationHandler<FirstPasswordGivenIntegrationEvent>
{
    private readonly PtNotifier _notifier;

    public FirstPasswordGivenIntegrationEventHandler(PtNotifier notifier)
    {
        _notifier = notifier;
    }

    public Task Handle(FirstPasswordGivenIntegrationEvent e, CancellationToken cancellationToken) =>
        _notifier.SendAsync(
            new PtNotification(
                e.GymId,
                new[] { e.UserId },
                NotificationType.General,
                AccountTexts.NewPasswordFromReception(e.GivenAtUtc),
                new Dictionary<string, string> { ["gymId"] = e.GymId.ToString(), ["type"] = "new_password" },
                NotificationDelivery.ListOnly),
            cancellationToken);
}
