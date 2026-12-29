using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Gyms.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>The clients of a coach who left read who goes on with them, and that coach reads who came.</summary>
internal sealed class TrainerLeftGymIntegrationEventHandler : INotificationHandler<TrainerLeftGymIntegrationEvent>
{
    private readonly PtNotifier _notifier;

    public TrainerLeftGymIntegrationEventHandler(PtNotifier notifier) => _notifier = notifier;

    public async Task Handle(TrainerLeftGymIntegrationEvent e, CancellationToken cancellationToken)
    {
        foreach (var clients in e.Clients.GroupBy(c => c.ToTrainerId))
            await TellAsync(e.GymId, clients.Key, clients.Select(c => c.MemberId).ToList(), cancellationToken);
    }

    private async Task TellAsync(Guid gymId, Guid coachId, List<Guid> members, CancellationToken cancellationToken)
    {
        var names = new List<string>();
        foreach (var member in members)
            names.Add(await _notifier.DisplayNameAsync(member, cancellationToken));

        var coachName = await _notifier.DisplayNameAsync(coachId, cancellationToken);
        var data = new Dictionary<string, string> { ["gymId"] = gymId.ToString() };
        await _notifier.SendAsync(
            new PtNotification(gymId, members, NotificationType.General, CoachChangedTexts.ForMember(coachName),
                MemberScreens.Opening(MemberScreens.Packages, new(data) { ["type"] = "coach_changed", ["trainerId"] = coachId.ToString() })),
            cancellationToken);
        await _notifier.SendAsync(
            new PtNotification(gymId, new[] { coachId }, NotificationType.NewClientAssigned, CoachChangedTexts.ForCoach(names),
                new(data) { ["type"] = "clients_received", ["route"] = members.Count == 1 ? $"/clients/{members[0]}" : "/clients" }),
            cancellationToken);
    }
}
