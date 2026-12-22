using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;

namespace GymApp.Modules.Gyms.Application.Queries.IsTrainerClient;

internal sealed class IsTrainerClientQueryHandler : IQueryHandler<IsTrainerClientQuery, bool>
{
    private readonly ITrainerAssignmentLookup _assignments;

    public IsTrainerClientQueryHandler(ITrainerAssignmentLookup assignments)
    {
        _assignments = assignments;
    }

    public async Task<Result<bool>> Handle(IsTrainerClientQuery request, CancellationToken cancellationToken) =>
        Result.Success(await _assignments.IsClientOfTrainerAsync(
            request.TrainerId, request.GymId, request.MemberId, cancellationToken));
}
