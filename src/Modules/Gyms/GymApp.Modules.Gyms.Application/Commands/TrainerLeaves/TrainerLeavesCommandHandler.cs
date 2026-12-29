using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.Services;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Modules.Gyms.Application.Commands.TrainerLeaves;

internal sealed class TrainerLeavesCommandHandler : ICommandHandler<TrainerLeavesCommand>
{
    private readonly IGymRepository _gyms;
    private readonly ICoachClients _clients;
    private readonly TrainerExit _exit;

    public TrainerLeavesCommandHandler(IGymRepository gyms, ICoachClients clients, TrainerExit exit)
    {
        _gyms = gyms;
        _clients = clients;
        _exit = exit;
    }

    public async Task<Result> Handle(TrainerLeavesCommand request, CancellationToken cancellationToken)
    {
        var gym = await _gyms.GetByIdAsync(request.GymId, cancellationToken);
        if (gym is null)
            return Result.Failure(GymErrors.NotFound);

        if (!await _exit.KnowsAsync(gym, request.TrainerId, cancellationToken))
            return Result.Failure(GymErrors.TrainerNotFound);

        if (!AllWorkHere(gym, request))
            return Result.Failure(GymErrors.NextCoachNotInGym);

        var work = await _clients.GetAsync(new CoachAtGym(request.GymId, request.TrainerId), cancellationToken);
        var moves = MovesOf(work.Clients, request.Clients);
        // Someone new became a client since the page was opened, or nobody was picked for them.
        if (moves.Count < work.Clients.Count && !request.Clients.MayWait)
            return Result.Failure(GymErrors.ClientsNeedACoach);

        await _exit.LeaveAsync(gym, request.TrainerId, moves, cancellationToken);
        return Result.Success();
    }

    private static bool AllWorkHere(Gym gym, TrainerLeavesCommand request)
    {
        var named = request.Clients.Named.Select(c => c.ToTrainerId);
        var next = request.Clients.Everybody is { } one ? named.Append(one) : named;
        return next.All(coach => coach != request.TrainerId && gym.TrainerIds.Contains(new TrainerId(coach)));
    }

    private static List<ClientMove> MovesOf(IReadOnlyList<CoachClient> clients, ClientsGoTo plan)
    {
        var named = plan.Named.ToDictionary(c => c.MemberId, c => c.ToTrainerId);
        return clients
            .Select(c => (c.MemberId, Next: named.TryGetValue(c.MemberId, out var own) ? own : plan.Everybody))
            .Where(c => c.Next is not null)
            .Select(c => new ClientMove(c.MemberId, c.Next!.Value))
            .ToList();
    }
}
