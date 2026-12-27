using GymApp.Modules.Gamification.Domain.Entities;
using GymApp.Modules.Gamification.Domain.Repositories;
using GymApp.Modules.Gamification.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using GymApp.Modules.Gamification.Domain.ValueObjects;

namespace GymApp.Modules.Gamification.Infrastructure.Repositories;

internal sealed class TrainerRatingRepository : ITrainerRatingRepository
{
    private readonly GamificationDbContext _dbContext;

    public TrainerRatingRepository(GamificationDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<IReadOnlyList<TrainerRating>> GetByTrainerAsync(
        Guid gymId,
        Guid trainerId,
        DateTimeRange range,
        CancellationToken cancellationToken = default)
    {
        return await _dbContext.TrainerRatings
            .AsNoTracking()
            .Where(tr => tr.GymId == gymId
                && tr.TrainerId == trainerId
                && tr.CreatedAt >= range.From
                && tr.CreatedAt <= range.To)
            .OrderByDescending(tr => tr.CreatedAt)
            .ToListAsync(cancellationToken);
    }

    public async Task<TrainerRating?> GetBySessionAsync(
        Guid sessionId,
        CancellationToken cancellationToken = default)
    {
        return await _dbContext.TrainerRatings
            .AsNoTracking()
            .FirstOrDefaultAsync(tr => tr.SessionId == sessionId, cancellationToken);
    }

    public async Task<StarTotals> GetStarTotalsAsync(
        Guid trainerId,
        Guid gymId,
        CancellationToken cancellationToken = default)
    {
        return await _dbContext.TrainerRatings
            .AsNoTracking()
            .Where(tr => tr.TrainerId == trainerId && tr.GymId == gymId)
            .GroupBy(tr => tr.TrainerId)
            .Select(ratings => new StarTotals(ratings.Count(), ratings.Sum(r => r.Stars)))
            .FirstOrDefaultAsync(cancellationToken) ?? StarTotals.None;
    }

    public async Task AddAsync(TrainerRating rating, CancellationToken cancellationToken = default)
    {
        await _dbContext.TrainerRatings.AddAsync(rating, cancellationToken);
    }
}
