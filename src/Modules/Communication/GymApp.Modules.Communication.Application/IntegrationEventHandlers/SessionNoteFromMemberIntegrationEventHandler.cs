using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>The member wrote a note after a session: their coach is told, and reads it on that session.</summary>
internal sealed class SessionNoteFromMemberIntegrationEventHandler : INotificationHandler<SessionNoteFromMemberIntegrationEvent>
{
    // A notice on a phone carries little; the whole note is on the session it opens.
    private const int LongestNote = 300;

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
        data["note"] = e.Note.Length > LongestNote ? $"{e.Note[..LongestNote]}…" : e.Note;
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.TrainerId }, NotificationType.MemberNews, MemberNewsTexts.NoteAfterSession(memberName), data),
            cancellationToken);
    }
}
