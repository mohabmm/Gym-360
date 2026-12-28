using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>The coach's page promises "they hear it": the member is told, and the tap opens that session.</summary>
internal sealed class SessionVoiceReportLeftIntegrationEventHandler : INotificationHandler<SessionVoiceReportLeftIntegrationEvent>
{
    private readonly PtNotifier _notifier;

    public SessionVoiceReportLeftIntegrationEventHandler(PtNotifier notifier)
    {
        _notifier = notifier;
    }

    public async Task Handle(SessionVoiceReportLeftIntegrationEvent e, CancellationToken cancellationToken)
    {
        var coachName = await _notifier.DisplayNameAsync(e.TrainerId, cancellationToken);
        var data = new Dictionary<string, string>
        {
            ["type"] = "voice_report",
            ["sessionId"] = e.SessionId.ToString(),
            ["gymId"] = e.GymId.ToString(),
        };
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.MemberId }, NotificationType.SessionRecap, VoiceReportTexts.ForMember(coachName),
                MemberScreens.Opening(MemberScreens.Session(e.SessionId), data)),
            cancellationToken);
    }
}
