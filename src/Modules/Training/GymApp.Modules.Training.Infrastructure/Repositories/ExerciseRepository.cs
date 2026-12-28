using GymApp.Modules.Training.Application.Exercises;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.Repositories;
using GymApp.Modules.Training.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Training.Infrastructure.Repositories;

internal sealed class ExerciseRepository : IExerciseRepository
{
    private readonly TrainingDbContext _dbContext;

    public ExerciseRepository(TrainingDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<IReadOnlyList<Exercise>> GetAllAsync(
        Guid? gymId,
        ExerciseFilter? filter = null,
        CancellationToken cancellationToken = default)
    {
        filter ??= ExerciseFilter.None;

        var query = _dbContext.Exercises
            .AsNoTracking()
            .Where(e => e.IsActive)
            .Where(e => e.Scope == ExerciseScope.Global || e.GymId == gymId);

        var exercises = await ApplyServerSideFilters(query, filter)
            .OrderBy(e => e.Name)
            .ToListAsync(cancellationToken);

        // In memory: MuscleGroups is persisted as a comma-joined string via a value converter, so EF
        // cannot translate a filter on it, and the search knows what the gym calls each exercise. The
        // handler already pages in memory, and a library is a few hundred rows.
        if (filter.MuscleGroup is { } muscleGroup)
            exercises = exercises.Where(e => e.MuscleGroups.Contains(muscleGroup)).ToList();

        return new ExerciseSearch(filter.SearchTerm).In(exercises);
    }

    private static IQueryable<Exercise> ApplyServerSideFilters(IQueryable<Exercise> query, ExerciseFilter filter)
    {
        if (filter.Category is { } category)
            query = query.Where(e => e.Category == category);

        if (filter.Equipment is { } equipment)
            query = query.Where(e => e.Equipment == equipment);

        return query;
    }

    public async Task AddAsync(Exercise exercise, CancellationToken cancellationToken = default)
    {
        await _dbContext.Exercises.AddAsync(exercise, cancellationToken);
    }

}
