using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Modules.Gyms.Application.Services;

/// <summary>
/// Takes a coach off the gym's list. That and the news of it are saved together; the rest follows
/// straight away (<see cref="CoachFarewell"/>).
/// </summary>
internal sealed class TrainerExit
{
    private readonly IGymRepository _gyms;
    private readonly IGymTrainerRequestRepository _requests;
    private readonly IGymsUnitOfWork _unitOfWork;
    private readonly CoachFarewell _farewell;

    public TrainerExit(
        IGymRepository gyms,
        IGymTrainerRequestRepository requests,
        IGymsUnitOfWork unitOfWork,
        CoachFarewell farewell)
    {
        _gyms = gyms;
        _requests = requests;
        _unitOfWork = unitOfWork;
        _farewell = farewell;
    }

    /// <summary>Is this one of the gym's coaches, or one who left it?</summary>
    public async Task<bool> KnowsAsync(Gym gym, Guid trainerId, CancellationToken cancellationToken) =>
        gym.TrainerIds.Contains(new TrainerId(trainerId))
        || await _requests.GetAsync(gym.Id, trainerId, cancellationToken) is not null
        || await _farewell.WasCoachHereAsync(new CoachAtGym(gym.Id, trainerId), cancellationToken);

    public async Task LeaveAsync(Gym gym, Guid trainerId, IReadOnlyList<ClientMove> clients, CancellationToken cancellationToken)
    {
        var departure = new CoachDeparture(new CoachAtGym(gym.Id, trainerId), DateTime.UtcNow, clients);
        var isNews = gym.TrainerIds.Contains(new TrainerId(trainerId)) || clients.Count > 0;

        gym.RemoveTrainer(new TrainerId(trainerId));
        await RememberTheyLeftAsync(gym.Id, trainerId, cancellationToken);
        _gyms.Update(gym);
        if (isNews)
            _farewell.Announce(departure);

        await _unitOfWork.SaveChangesAsync(cancellationToken);
        await _farewell.CompleteAsync(departure, cancellationToken);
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
