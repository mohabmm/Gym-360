using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.ValueObjects;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>
/// pt.dual_session_logging — the trainee said "not me", or took it back: alert the desk and the coach.
/// </summary>
internal sealed class SessionDisputedIntegrationEventHandler
    : INotificationHandler<SessionDisputedIntegrationEvent>, INotificationHandler<SessionDisputeTakenBackIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly IGymDeskLookup _desk;
    private readonly PtNotifier _notifier;

    public SessionDisputedIntegrationEventHandler(IFeatureFlagService featureFlags, IGymDeskLookup desk, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _desk = desk;
        _notifier = notifier;
    }

    public Task Handle(SessionDisputedIntegrationEvent e, CancellationToken cancellationToken) =>
        TellAsync(
            new Dispute(e.GymId, "session_disputed") { TrainerId = e.TrainerId, MemberId = e.MemberId, SessionId = e.SessionId },
            SessionObjectionTexts.SessionDisputed, SessionObjectionTexts.SessionDisputedForCoach, cancellationToken);

    public Task Handle(SessionDisputeTakenBackIntegrationEvent e, CancellationToken cancellationToken) =>
        TellAsync(
            new Dispute(e.GymId, "session_dispute_taken_back") { TrainerId = e.TrainerId, MemberId = e.MemberId, SessionId = e.SessionId },
            SessionObjectionTexts.SessionDisputeTakenBack, SessionObjectionTexts.SessionDisputeTakenBack, cancellationToken);

    private async Task TellAsync(
        Dispute about, Func<string, NotificationText> forDesk, Func<string, NotificationText> forCoach, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(about.GymId, FeatureKeys.PtDualSessionLogging, cancellationToken))
            return;

        // Reception answers it; the owner hears of it too, since it is about money.
        var desk = (await _desk.GetDeskUserIdsAsync(about.GymId, cancellationToken))
            .Union(await _desk.GetDecidersAsync(about.GymId, cancellationToken))
            .ToList();
        var memberName = await _notifier.DisplayNameAsync(about.MemberId, cancellationToken);

        await _notifier.SendAsync(about.Notice(desk, forDesk(memberName)), cancellationToken);
        // Someone who is both desk and coach hears it once, as the desk.
        if (!desk.Contains(about.TrainerId))
            await _notifier.SendAsync(about.Notice(new[] { about.TrainerId }, forCoach(memberName)), cancellationToken);
    }

    private sealed record Dispute(Guid GymId, string Type)
    {
        public required Guid TrainerId { get; init; }
        public required Guid MemberId { get; init; }
        public required Guid SessionId { get; init; }

        public PtNotification Notice(IReadOnlyCollection<Guid> to, NotificationText text) =>
            new(GymId, to, NotificationType.SessionDisputed, text, new Dictionary<string, string>
            {
                ["type"] = Type,
                ["sessionId"] = SessionId.ToString(),
                ["memberId"] = MemberId.ToString(),
                ["gymId"] = GymId.ToString(),
            });
    }
}
