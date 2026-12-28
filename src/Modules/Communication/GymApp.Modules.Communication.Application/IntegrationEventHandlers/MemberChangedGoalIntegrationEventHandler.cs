using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Progress.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>The member changed their goal or its date: their coach is told, and gives a new estimate.</summary>
internal sealed class MemberChangedGoalIntegrationEventHandler : INotificationHandler<MemberChangedGoalIntegrationEvent>
{
    private readonly PtNotifier _notifier;

    public MemberChangedGoalIntegrationEventHandler(PtNotifier notifier)
    {
        _notifier = notifier;
    }

    public async Task Handle(MemberChangedGoalIntegrationEvent e, CancellationToken cancellationToken)
    {
        var memberName = await _notifier.DisplayNameAsync(e.MemberId, cancellationToken);
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.TrainerId }, NotificationType.MemberNews, MemberNewsTexts.GoalChanged(memberName),
                CoachScreens.OpeningClient(e.GymId, e.MemberId, "goal_changed")),
            cancellationToken);
    }
}
