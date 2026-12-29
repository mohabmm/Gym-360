using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>The member wrote a note after a session: their coach is told, and reads it on that session.</summary>
internal sealed class SessionNoteFromMemberIntegrationEventHandler : INotificationHandler<SessionNoteFromMemberIntegrationEvent>
{
    private readonly PtNotifier _notifier;

    public SessionNoteFromMemberIntegrationEventHandler(PtNotifier notifier)
    {
        _notifier = notifier;
    }

    public async Task Handle(SessionNoteFromMemberIntegrationEvent e, CancellationToken cancellationToken)
    {
        var memberName = await _notifier.DisplayNameAsync(e.MemberId, cancellationToken);
        var data = CoachScreens.OpeningClient(e.GymId, e.MemberId, "session_note");
        data["sessionId"] = e.SessionId.ToString();
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.TrainerId }, NotificationType.MemberNews, MemberNewsTexts.NoteAfterSession(memberName), data),
            cancellationToken);
    }
}
