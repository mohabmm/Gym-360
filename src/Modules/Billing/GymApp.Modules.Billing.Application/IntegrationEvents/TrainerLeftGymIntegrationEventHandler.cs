using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Billing.Application.IntegrationEvents;

/// <summary>
/// The sessions left with a coach who stopped working at the gym. They normally moved when the owner
/// pressed the button; this is for the time the server stopped in between.
/// </summary>
internal sealed class TrainerLeftGymIntegrationEventHandler : INotificationHandler<TrainerLeftGymIntegrationEvent>
{
    private readonly ICoachClients _clients;

    public TrainerLeftGymIntegrationEventHandler(ICoachClients clients) => _clients = clients;

    public Task Handle(TrainerLeftGymIntegrationEvent e, CancellationToken cancellationToken) =>
        _clients.HandOverAsync(
            new CoachAtGym(e.GymId, e.TrainerId),
            e.Clients.Select(c => new ClientMove(c.MemberId, c.ToTrainerId)).ToList(),
            cancellationToken);
}
