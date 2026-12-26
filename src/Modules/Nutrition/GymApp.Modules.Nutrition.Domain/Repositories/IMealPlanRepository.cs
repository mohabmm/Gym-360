using GymApp.Modules.Nutrition.Domain.Entities;

namespace GymApp.Modules.Nutrition.Domain.Repositories;

public interface IMealPlanRepository
{
    Task<MealPlan?> GetByIdAsync(Guid id, CancellationToken cancellationToken = default);
    Task<List<MealPlan>> GetByTrainerAsync(Guid trainerId, Guid gymId, CancellationToken cancellationToken = default);
    Task<List<MealPlan>> GetByClientAsync(Guid clientId, Guid gymId, CancellationToken cancellationToken = default);

    /// <summary>The plan the client follows now: the newest one given to them; null when there is none.</summary>
    Task<MealPlan?> GetCurrentForClientAsync(GymClient client, CancellationToken cancellationToken = default);

    /// <summary>
    /// The plans the client followed since <paramref name="fromUtc"/>, oldest first: the one in
    /// effect at that moment and every plan given after it.
    /// </summary>
    Task<List<MealPlan>> GetForClientSinceAsync(GymClient client, DateTime fromUtc, CancellationToken cancellationToken = default);

    Task<List<MealPlan>> GetTemplatesAsync(Guid gymId, CancellationToken cancellationToken = default);
    Task AddAsync(MealPlan mealPlan, CancellationToken cancellationToken = default);
    void Update(MealPlan mealPlan);
}

/// <summary>A client in one gym: their plans there are not the ones another gym gave them.</summary>
public readonly record struct GymClient(Guid ClientId, Guid GymId);
