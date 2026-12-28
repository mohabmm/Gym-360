using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Scheduling.Domain.Errors;

namespace GymApp.Modules.Scheduling.Application.Queries.GetCoachSessionScope;

internal sealed class GetCoachSessionScopeQueryHandler : IQueryHandler<GetCoachSessionScopeQuery, SessionListScope>
{
    private readonly ITrainerAssignmentLookup _assignments;

    public GetCoachSessionScopeQueryHandler(ITrainerAssignmentLookup assignments)
    {
        _assignments = assignments;
    }

    public async Task<Result<SessionListScope>> Handle(
        GetCoachSessionScopeQuery request, CancellationToken cancellationToken)
    {
        // The coach's own sessions.
        if (!AsksForOneMember(request.Asked, out var memberId))
            return Result.Success(request.Asked with { TrainerId = request.CoachId });

        var isClient = await _assignments.IsClientOfTrainerAsync(
            request.CoachId, request.GymId, memberId, cancellationToken);

        if (!isClient)
            return Result.Failure<SessionListScope>(SchedulingErrors.MemberNotYourClient);

        // A client who left for another coach: his own sessions with them, not the next coach's.
        var current = await _assignments.GetClientsForTrainerAsync(request.CoachId, request.GymId, cancellationToken);
        return Result.Success(current.Contains(memberId) ? request.Asked : request.Asked with { TrainerId = request.CoachId });
    }

    // memberId alone: the coach opened a client's page and wants that member's sessions.
    private static bool AsksForOneMember(SessionListScope asked, out Guid memberId)
    {
        memberId = asked.MemberId ?? Guid.Empty;
        return asked.TrainerId is null && asked.MemberId is not null;
    }
}
