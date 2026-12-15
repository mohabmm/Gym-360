using GymApp.Common.Application.Messaging;
using GymApp.Modules.Training.Application.DTOs;

namespace GymApp.Modules.Training.Application.Queries.GetMyWorkoutAssignments;

/// <summary>
/// Workout assignments for <paramref name="ClientId"/> at a gym. When
/// <paramref name="TrainerId"/> is set, only assignments made by that trainer
/// are returned, so a trainer can see what they gave a client and nothing else.
/// </summary>
public sealed record GetMyWorkoutAssignmentsQuery(
    Guid ClientId,
    Guid GymId,
    Guid? TrainerId = null) : IQuery<List<WorkoutAssignmentDto>>;
