using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Gyms.Shared;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

/// <summary>
/// Removing a coach (POST /gyms/{gymId}/trainers/{trainerId}/reject) marks their join request
/// Rejected and takes them off the gym's coach roster; both are read here.
/// </summary>
internal sealed class RemovedTrainerLookup : IRemovedTrainerLookup
{
    private readonly GymsDbContext _dbContext;

    public RemovedTrainerLookup(GymsDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<bool> IsRemovedAsync(Guid gymId, Guid trainerId, CancellationToken cancellationToken = default)
    {
        var rejected = await _dbContext.GymTrainerRequests
            .AsNoTracking()
            .AnyAsync(r => r.GymId == gymId
                           && r.TrainerId == trainerId
                           && r.Status == TrainerRequestStatus.Rejected, cancellationToken);
        if (!rejected)
            return false;

        var gym = await _dbContext.Gyms
            .AsNoTracking()
            .FirstOrDefaultAsync(g => g.Id == gymId, cancellationToken);

        // Back on the roster (staff added the coach again): not removed.
        return gym is null || !gym.TrainerIds.Contains(new TrainerId(trainerId));
    }
}
