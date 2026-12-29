using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>
/// pt.dual_session_logging: a session was taken back. The member is told, and the coach who logged it,
/// unless he undid it himself.
/// </summary>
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
                await TextForMemberAsync(e, cancellationToken), MemberScreens.Opening(MemberScreens.Sessions, data)),
            cancellationToken);

        if (e.TakenBack is { ByCoach: true })
            return;

        var memberName = await _notifier.DisplayNameAsync(e.MemberId, cancellationToken);
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.TrainerId }, NotificationType.SessionDisputed,
                TextForCoach(e, memberName), data),
            cancellationToken);
    }

    private async Task<NotificationText> TextForMemberAsync(SessionReversedIntegrationEvent e, CancellationToken cancellationToken) =>
        e.TakenBack is { } back
            ? SessionNoticeTexts.SessionTakenBackForMember(await _notifier.DisplayNameAsync(e.TrainerId, cancellationToken), back)
            : SessionObjectionTexts.SessionReversedForMember();

    private static NotificationText TextForCoach(SessionReversedIntegrationEvent e, string memberName) =>
        e.TakenBack is { } back
            ? SessionNoticeTexts.SessionTakenBackForCoach(memberName, back)
            : SessionObjectionTexts.SessionReversedForCoach(memberName);
}
