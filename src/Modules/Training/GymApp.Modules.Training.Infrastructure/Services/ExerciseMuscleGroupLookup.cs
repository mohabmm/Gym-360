using GymApp.Modules.Training.Infrastructure.Data;
using GymApp.Modules.Training.Shared;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Training.Infrastructure.Services;

internal sealed class ExerciseMuscleGroupLookup : IExerciseMuscleGroupLookup
{
    private readonly TrainingDbContext _dbContext;

    public ExerciseMuscleGroupLookup(TrainingDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<IReadOnlyDictionary<Guid, IReadOnlyList<string>>> GetAsync(
        IReadOnlyCollection<Guid> exerciseIds,
        CancellationToken cancellationToken = default)
    {
        if (exerciseIds.Count == 0)
            return new Dictionary<Guid, IReadOnlyList<string>>();

        var ids = exerciseIds.Distinct().ToList();
        var exercises = await _dbContext.Exercises
            .AsNoTracking()
            .Where(e => ids.Contains(e.Id))
            .Select(e => new { e.Id, e.MuscleGroups })
            .ToListAsync(cancellationToken);

        return exercises.ToDictionary(
            e => e.Id,
            e => (IReadOnlyList<string>)e.MuscleGroups.Select(m => m.ToString()).ToList());
    }
}
