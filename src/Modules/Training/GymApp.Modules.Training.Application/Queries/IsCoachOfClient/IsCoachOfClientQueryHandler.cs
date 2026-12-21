using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;

namespace GymApp.Modules.Training.Application.Queries.IsCoachOfClient;

internal sealed class IsCoachOfClientQueryHandler : IQueryHandler<IsCoachOfClientQuery, bool>
{
    private readonly ITrainerAssignmentLookup _assignments;

    public IsCoachOfClientQueryHandler(ITrainerAssignmentLookup assignments)
    {
        _assignments = assignments;
    }

    public async Task<Result<bool>> Handle(IsCoachOfClientQuery request, CancellationToken cancellationToken)
    {
        var clients = await _assignments.GetClientsForTrainerAsync(request.TrainerId, request.GymId, cancellationToken);
        return Result.Success(clients.Contains(request.ClientId));
    }
}
