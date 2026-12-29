using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Gyms.Application.Services;

/// <summary>A coach who left a gym, and who trains their clients from now on.</summary>
internal sealed record CoachDeparture(CoachAtGym Coach, DateTime LeftAtUtc, IReadOnlyList<ClientMove> Clients);

/// <summary>
/// What a coach leaves behind outside the gym's own list: the clients' sessions, and the coach's sign-in.
/// Both end straight away; were one of them to fail, the news of it does it.
/// </summary>
internal sealed class CoachFarewell
{
    private readonly IIntegrationEventPublisher _events;
    private readonly ICoachClients _clients;
    private readonly IGymJobs _jobs;

    public CoachFarewell(IIntegrationEventPublisher events, ICoachClients clients, IGymJobs jobs)
    {
        _events = events;
        _clients = clients;
        _jobs = jobs;
    }

    /// <summary>The caller saves it together with the gym's list.</summary>
    public void Announce(CoachDeparture departure) =>
        _events.Enqueue(new TrainerLeftGymIntegrationEvent(
            departure.Coach.GymId,
            departure.Coach.TrainerId,
            departure.LeftAtUtc,
            departure.Clients.Select(c => new ClientHandedOver(c.MemberId, c.ToTrainerId)).ToList()));

    public async Task CompleteAsync(CoachDeparture departure, CancellationToken cancellationToken)
    {
        var coach = departure.Coach;
        await _clients.HandOverAsync(coach, departure.Clients, cancellationToken);
        await _jobs.EndAsync(new EndedJob(Worker(coach), departure.LeftAtUtc, GymJob.Coach), cancellationToken);
    }

    /// <summary>Did they ever sign in here as a coach? One whose adding stopped halfway is on no list of the gym's.</summary>
    public Task<bool> WasCoachHereAsync(CoachAtGym coach, CancellationToken cancellationToken) =>
        _jobs.HasWorkedAtAsync(Worker(coach), GymJob.Coach, cancellationToken);

    private static WorkerAtGym Worker(CoachAtGym coach) => new(coach.GymId, coach.TrainerId);
}
