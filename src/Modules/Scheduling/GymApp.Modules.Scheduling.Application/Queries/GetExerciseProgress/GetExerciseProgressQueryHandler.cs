using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Training.Shared;

namespace GymApp.Modules.Scheduling.Application.Queries.GetExerciseProgress;

internal sealed class GetExerciseProgressQueryHandler : IQueryHandler<GetExerciseProgressQuery, ExerciseProgressDto>
{
    private readonly ISessionRepository _sessions;
    private readonly IPtProgressScopeLookup _scopeLookup;
    private readonly ITrainerAssignmentLookup _assignments;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IExerciseMuscleGroupLookup _muscleGroups;

    public GetExerciseProgressQueryHandler(
        ISessionRepository sessions,
        IPtProgressScopeLookup scopeLookup,
        ITrainerAssignmentLookup assignments,
        IFeatureFlagService featureFlags,
        IExerciseMuscleGroupLookup muscleGroups)
    {
        _sessions = sessions;
        _scopeLookup = scopeLookup;
        _assignments = assignments;
        _featureFlags = featureFlags;
        _muscleGroups = muscleGroups;
    }

    public async Task<Result<ExerciseProgressDto>> Handle(GetExerciseProgressQuery request, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtExerciseProgress, cancellationToken))
            return Result.Failure<ExerciseProgressDto>(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtExerciseProgress));

        if (!await CanReadAsync(request, cancellationToken))
            return Result.Failure<ExerciseProgressDto>(SchedulingErrors.ExerciseProgressForbidden);

        var member = new MemberInGym(request.GymId, request.MemberId);
        var sessions = await _sessions.GetCompletedWithExerciseLogsByMemberAsync(member, cancellationToken);
        var attended = await _sessions.GetAttendedByMemberAsync(member, cancellationToken);
        var scope = await _scopeLookup.GetScopeAsync(request.MemberId, request.GymId, cancellationToken);

        var muscles = await _muscleGroups.GetAsync(ExerciseProgressCalculator.ExerciseIdsOf(sessions), cancellationToken);
        return Result.Success(ExerciseProgressCalculator.Build(sessions, scope, muscles, attended));
    }

    // The member, a coach who trained them here, or the coach of their active package.
    private async Task<bool> CanReadAsync(GetExerciseProgressQuery request, CancellationToken cancellationToken)
    {
        if (request.CallerId == request.MemberId)
            return true;

        var participants = new SessionParticipants(request.GymId, request.CallerId, request.MemberId);
        if (await _sessions.HasSessionWithMemberAsync(participants, cancellationToken))
            return true;

        var clients = await _assignments.GetClientsForTrainerAsync(request.CallerId, request.GymId, cancellationToken);
        return clients.Contains(request.MemberId);
    }
}
