using GymApp.Modules.Training.Domain.Entities;

namespace GymApp.Modules.Training.Domain.Repositories;

public interface IWorkoutAssignmentRepository
{
    Task<IReadOnlyList<WorkoutAssignment>> GetByClientAsync(Guid clientId, Guid gymId, CancellationToken cancellationToken = default);
    Task AddAsync(WorkoutAssignment assignment, CancellationToken cancellationToken = default);
}
