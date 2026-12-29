using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Shared;
using MediatR;

namespace GymApp.Modules.Identity.Application.IntegrationEvents;

/// <summary>
/// The sign-in of whoever stopped working at a gym. It normally ended when the owner pressed the
/// button; this is for the time the server stopped in between.
/// </summary>
internal sealed class PeopleWhoLeftTheGymHandler
    : INotificationHandler<StaffLeftGymIntegrationEvent>, INotificationHandler<TrainerLeftGymIntegrationEvent>
{
    private readonly IGymJobs _jobs;

    public PeopleWhoLeftTheGymHandler(IGymJobs jobs) => _jobs = jobs;

    public Task Handle(StaffLeftGymIntegrationEvent e, CancellationToken cancellationToken) =>
        _jobs.EndAsync(new EndedJob(new WorkerAtGym(e.GymId, e.UserId), e.LeftAtUtc), cancellationToken);

    public Task Handle(TrainerLeftGymIntegrationEvent e, CancellationToken cancellationToken) =>
        _jobs.EndAsync(new EndedJob(new WorkerAtGym(e.GymId, e.TrainerId), e.LeftAtUtc, GymJob.Coach), cancellationToken);
}
