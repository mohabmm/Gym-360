using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Application.Services;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;

namespace GymApp.Modules.Gyms.Application.Commands.RejectTrainer;

/// <summary>
/// Turns down a coach who asked to join. Older pages also use it for a coach of the gym who leaves:
/// the clients then keep their sessions and wait for another coach.
/// </summary>
internal sealed class RejectTrainerCommandHandler : ICommandHandler<RejectTrainerCommand>
{
    private readonly IGymRepository _gymRepository;
    private readonly TrainerExit _exit;

    public RejectTrainerCommandHandler(IGymRepository gymRepository, TrainerExit exit)
    {
        _gymRepository = gymRepository;
        _exit = exit;
    }

    public async Task<Result> Handle(RejectTrainerCommand request, CancellationToken cancellationToken)
    {
        var gym = await _gymRepository.GetByIdAsync(request.GymId, cancellationToken);
        if (gym is null)
            return Result.Failure(GymErrors.NotFound);

        if (!await _exit.KnowsAsync(gym, request.TrainerId, cancellationToken))
            return Result.Failure(GymErrors.TrainerNotFound);

        await _exit.LeaveAsync(gym, request.TrainerId, [], cancellationToken);
        return Result.Success();
    }
}
