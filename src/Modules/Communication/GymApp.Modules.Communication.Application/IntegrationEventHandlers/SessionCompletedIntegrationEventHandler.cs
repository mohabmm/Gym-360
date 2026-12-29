using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>
/// The member hears of a session that was recorded. The coach does not: he has just recorded it, and a
/// day of his own work in the list hid the client who objected and the one who wants a package.
/// </summary>
internal sealed class SessionCompletedIntegrationEventHandler : INotificationHandler<SessionCompletedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public SessionCompletedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(SessionCompletedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        // pt.dual_session_logging: ask the trainee to confirm (in-app + push) instead of the
        // plain "session completed" note.
        var memberConfirms = await _featureFlags.IsEnabledAsync(
            notification.GymId, FeatureKeys.PtDualSessionLogging, cancellationToken);

        var coachName = await _notifier.DisplayNameAsync(notification.TrainerId, cancellationToken);
        await _notifier.SendAsync(memberConfirms ? ConfirmRequest(notification, coachName) : ForMember(notification), cancellationToken);
    }

    private static PtNotification ForMember(SessionCompletedIntegrationEvent e) =>
        new(e.GymId, new[] { e.MemberId }, NotificationType.SessionReminder,
            NotificationTexts.SessionCompletedForMember(),
            MemberScreens.Opening(MemberScreens.Sessions, DataOf(e)))
        {
            Delivery = NotificationDelivery.ListOnly,
        };

    private static PtNotification ConfirmRequest(SessionCompletedIntegrationEvent e, string coachName) =>
        new(e.GymId, new[] { e.MemberId }, NotificationType.SessionConfirmation,
            PtNotificationTexts.SessionConfirmRequest(coachName),
            MemberScreens.Opening(MemberScreens.Sessions, DataOf(e, "session_confirm")));

    private static Dictionary<string, string> DataOf(SessionCompletedIntegrationEvent e, string type) =>
        new(DataOf(e)) { ["type"] = type };

    private static Dictionary<string, string> DataOf(SessionCompletedIntegrationEvent e) => new()
    {
        ["sessionId"] = e.SessionId.ToString(),
        ["gymId"] = e.GymId.ToString(),
    };
}
