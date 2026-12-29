using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>
/// pt.dual_session_logging: the desk kept a disputed session. The member who objected is answered, and
/// the tap opens the session itself; without it they only saw their objection disappear. The coach, who
/// was told of the objection, is told how it ended.
/// </summary>
internal sealed class SessionDisputeRejectedIntegrationEventHandler
    : INotificationHandler<SessionDisputeRejectedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public SessionDisputeRejectedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(SessionDisputeRejectedIntegrationEvent e, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(e.GymId, FeatureKeys.PtDualSessionLogging, cancellationToken))
            return;

        var data = new Dictionary<string, string>
        {
            ["type"] = "session_kept",
            ["sessionId"] = e.SessionId.ToString(),
            ["memberId"] = e.MemberId.ToString(),
            ["gymId"] = e.GymId.ToString(),
        };
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.MemberId }, NotificationType.SessionDisputed,
                SessionObjectionTexts.SessionKeptForMember(), MemberScreens.Opening(MemberScreens.Session(e.SessionId), data)),
            cancellationToken);

        var memberName = await _notifier.DisplayNameAsync(e.MemberId, cancellationToken);
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.TrainerId }, NotificationType.SessionDisputed,
                SessionObjectionTexts.SessionKeptForCoach(memberName), data),
            cancellationToken);
    }
}
