using GymApp.Common.Domain;

namespace GymApp.Modules.Scheduling.IntegrationEvents;

/// <summary>
/// The coach logged the exercises of a session for the first time (later edits don't raise it),
/// so the member can be told their session recap is ready.
/// </summary>
public sealed record SessionExercisesLoggedIntegrationEvent(
    Guid SessionId,
    Guid GymId,
    Guid TrainerId,
    Guid MemberId,
    int ExerciseCount) : IIntegrationEvent;
