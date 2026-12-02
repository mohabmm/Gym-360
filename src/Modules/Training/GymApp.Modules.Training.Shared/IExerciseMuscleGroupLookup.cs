namespace GymApp.Modules.Training.Shared;

/// <summary>
/// pt.exercise_progress: the muscle groups each library exercise works, so the progress board can
/// show a member's muscle balance. Implementation lives in Training (it owns the exercise library).
/// </summary>
public interface IExerciseMuscleGroupLookup
{
    /// <summary>
    /// Muscle groups per exercise id, as names (Chest, Back, Shoulders, Biceps, Triceps, Legs, Glutes,
    /// Core, Cardio, FullBody). Ids not found in the library are left out of the result.
    /// </summary>
    Task<IReadOnlyDictionary<Guid, IReadOnlyList<string>>> GetAsync(
        IReadOnlyCollection<Guid> exerciseIds,
        CancellationToken cancellationToken = default);
}
