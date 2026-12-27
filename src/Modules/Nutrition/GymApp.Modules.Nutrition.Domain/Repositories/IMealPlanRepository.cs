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

    /// <summary>The plan each of these clients follows now; one with no plan is left out.</summary>
    Task<List<CurrentPlan>> GetCurrentForClientsAsync(Guid gymId, IReadOnlyCollection<Guid> clientIds, CancellationToken cancellationToken = default);

    /// <summary>The coach's own templates, the last changed first. Another coach's are never among them.</summary>
    Task<List<MealPlan>> GetTemplatesAsync(GymCoach coach, CancellationToken cancellationToken = default);

    /// <summary>One of the coach's own templates, to change or delete; null for anyone else's.</summary>
    Task<MealPlan?> GetTemplateAsync(GymCoach coach, Guid id, CancellationToken cancellationToken = default);

    Task AddAsync(MealPlan mealPlan, CancellationToken cancellationToken = default);
    void Update(MealPlan mealPlan);
    void Remove(MealPlan mealPlan);
}

/// <summary>A client in one gym: their plans there are not the ones another gym gave them.</summary>
public readonly record struct GymClient(Guid ClientId, Guid GymId);

/// <summary>A coach in one gym: their templates there are theirs alone.</summary>
public readonly record struct GymCoach(Guid TrainerId, Guid GymId);

/// <summary>What a client follows now, to tell their coach before another plan takes its place.</summary>
public sealed record CurrentPlan(Guid ClientId, string Name, string? NameEn, decimal DailyCalories);
