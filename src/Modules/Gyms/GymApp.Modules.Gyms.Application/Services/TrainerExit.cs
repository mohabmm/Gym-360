using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Gyms.Application.Services;

/// <summary>
/// Takes a coach off the gym. The list and the event are saved together; the clients' sessions and
/// the coach's sign-in then follow straight away. Were one of those to fail, the event does it.
/// </summary>
internal sealed class TrainerExit
{
    private readonly IGymRepository _gyms;
    private readonly IGymTrainerRequestRepository _requests;
    private readonly IGymsUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _events;
    private readonly ICoachClients _clients;
    private readonly IGymJobs _jobs;

    public TrainerExit(
        IGymRepository gyms,
        IGymTrainerRequestRepository requests,
        IGymsUnitOfWork unitOfWork,
        IIntegrationEventPublisher events,
        ICoachClients clients,
        IGymJobs jobs)
    {
        _gyms = gyms;
        _requests = requests;
        _unitOfWork = unitOfWork;
        _events = events;
        _clients = clients;
        _jobs = jobs;
    }

    /// <summary>Is this one of the gym's coaches, or one who left it?</summary>
    public async Task<bool> KnowsAsync(Gym gym, Guid trainerId, CancellationToken cancellationToken) =>
        gym.TrainerIds.Contains(new TrainerId(trainerId))
        || await _requests.GetAsync(gym.Id, trainerId, cancellationToken) is not null;

    public async Task LeaveAsync(Gym gym, Guid trainerId, IReadOnlyList<ClientMove> clients, CancellationToken cancellationToken)
    {
        var leftAt = DateTime.UtcNow;
        var isNews = gym.TrainerIds.Contains(new TrainerId(trainerId)) || clients.Count > 0;

        gym.RemoveTrainer(new TrainerId(trainerId));
        await RememberTheyLeftAsync(gym.Id, trainerId, cancellationToken);
        _gyms.Update(gym);
        if (isNews)
        {
            _events.Enqueue(new TrainerLeftGymIntegrationEvent(
                gym.Id, trainerId, leftAt, clients.Select(c => new ClientHandedOver(c.MemberId, c.ToTrainerId)).ToList()));
        }

        await _unitOfWork.SaveChangesAsync(cancellationToken);

        await _clients.HandOverAsync(new CoachAtGym(gym.Id, trainerId), clients, cancellationToken);
        await _jobs.EndAsync(gym.Id, trainerId, leftAt, cancellationToken);
    }

    private async Task RememberTheyLeftAsync(Guid gymId, Guid trainerId, CancellationToken cancellationToken)
    {
        var request = await _requests.GetAsync(gymId, trainerId, cancellationToken);
        if (request is null)
        {
            await _requests.AddAsync(GymTrainerRequest.CreateRejected(gymId, trainerId), cancellationToken);
            return;
        }

        request.Reject();
        _requests.Update(request);
    }
}
