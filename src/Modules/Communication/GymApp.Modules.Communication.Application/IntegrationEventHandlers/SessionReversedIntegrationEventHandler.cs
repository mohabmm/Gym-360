using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>pt.dual_session_logging: the desk took a disputed session back. The member who objected and the coach who logged it are told.</summary>
internal sealed class SessionReversedIntegrationEventHandler : INotificationHandler<SessionReversedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public SessionReversedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(SessionReversedIntegrationEvent e, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(e.GymId, FeatureKeys.PtDualSessionLogging, cancellationToken))
            return;

        var data = new Dictionary<string, string>
        {
            ["type"] = "session_reversed",
            ["sessionId"] = e.SessionId.ToString(),
            ["memberId"] = e.MemberId.ToString(),
            ["gymId"] = e.GymId.ToString(),
        };
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.MemberId }, NotificationType.SessionDisputed,
                PtNotificationTexts.SessionReversedForMember(), MemberScreens.Opening(MemberScreens.Sessions, data)),
            cancellationToken);

        var memberName = await _notifier.DisplayNameAsync(e.MemberId, cancellationToken);
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.TrainerId }, NotificationType.SessionDisputed,
                PtNotificationTexts.SessionReversedForCoach(memberName), data),
            cancellationToken);
    }
}
