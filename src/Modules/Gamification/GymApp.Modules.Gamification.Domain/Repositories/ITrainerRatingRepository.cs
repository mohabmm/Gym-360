using GymApp.Modules.Gamification.Domain.Entities;
using GymApp.Modules.Gamification.Domain.ValueObjects;

namespace GymApp.Modules.Gamification.Domain.Repositories;

public interface ITrainerRatingRepository
{
    Task<IReadOnlyList<TrainerRating>> GetByTrainerAsync(
        Guid gymId,
        Guid trainerId,
        DateTimeRange range,
        CancellationToken cancellationToken = default);

    Task<TrainerRating?> GetBySessionAsync(
        Guid sessionId,
        CancellationToken cancellationToken = default);

    /// <summary>How many ratings the coach has in the gym and their stars added up.</summary>
    Task<StarTotals> GetStarTotalsAsync(
        Guid trainerId,
        Guid gymId,
        CancellationToken cancellationToken = default);

    Task AddAsync(
        TrainerRating rating,
        CancellationToken cancellationToken = default);
}
