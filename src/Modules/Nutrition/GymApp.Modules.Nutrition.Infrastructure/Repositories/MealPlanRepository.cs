using System.Linq.Expressions;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Nutrition.Infrastructure.Repositories;

internal sealed class MealPlanRepository : IMealPlanRepository
{
    private readonly NutritionDbContext _dbContext;

    public MealPlanRepository(NutritionDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<MealPlan?> GetByIdAsync(Guid id, CancellationToken cancellationToken = default)
    {
        return await _dbContext.MealPlans
            .Include(m => m.Days)
            .FirstOrDefaultAsync(m => m.Id == id, cancellationToken);
    }

    public Task<List<MealPlan>> GetByTrainerAsync(
        Guid trainerId,
        Guid gymId,
        CancellationToken cancellationToken = default) =>
        ListRecentlyUpdatedAsync(m => m.TrainerId == trainerId && m.GymId == gymId, cancellationToken);

    public Task<List<MealPlan>> GetByClientAsync(
        Guid clientId,
        Guid gymId,
        CancellationToken cancellationToken = default) =>
        ListRecentlyUpdatedAsync(m => m.ClientId == clientId && m.GymId == gymId, cancellationToken);

    public async Task<MealPlan?> GetCurrentForClientAsync(
        GymClient client,
        CancellationToken cancellationToken = default)
    {
        var newest = await PlansOf(client)
            .OrderByDescending(m => m.UpdatedAt)
            .ThenByDescending(m => m.CreatedAt)
            .FirstOrDefaultAsync(cancellationToken);
        // The one before a stopped plan does not come back to life.
        return newest is { StoppedAt: null } ? newest : null;
    }

    public async Task<List<MealPlan>> GetForClientSinceAsync(
        GymClient client,
        DateTime fromUtc,
        CancellationToken cancellationToken = default)
    {
        var inEffect = await PlansOf(client)
            .Where(m => m.CreatedAt < fromUtc)
            .MaxAsync(m => (DateTime?)m.CreatedAt, cancellationToken);
        var start = inEffect ?? fromUtc;
        return await PlansOf(client)
            .Where(m => m.CreatedAt >= start)
            .OrderBy(m => m.CreatedAt)
            .ToListAsync(cancellationToken);
    }

    private IQueryable<MealPlan> PlansOf(GymClient client) =>
        ReadOnlyPlansWithDays().Where(m => m.ClientId == client.ClientId && m.GymId == client.GymId && !m.IsTemplate);

    public async Task<List<CurrentPlan>> GetCurrentForClientsAsync(
        Guid gymId,
        IReadOnlyCollection<Guid> clientIds,
        CancellationToken cancellationToken = default)
    {
        var plans = await _dbContext.MealPlans
            .AsNoTracking()
            .Where(m => m.GymId == gymId && !m.IsTemplate && m.ClientId != null && clientIds.Contains(m.ClientId.Value))
            .OrderByDescending(m => m.UpdatedAt)
            .ThenByDescending(m => m.CreatedAt)
            .Select(m => new { m.StoppedAt, Plan = new CurrentPlan(m.ClientId!.Value, m.Name, m.Description, m.DailyCalorieTarget) })
            .ToListAsync(cancellationToken);
        return plans.DistinctBy(p => p.Plan.ClientId).Where(p => p.StoppedAt is null).Select(p => p.Plan).ToList();
    }

    public Task<List<MealPlan>> GetTemplatesAsync(GymCoach coach, CancellationToken cancellationToken = default) =>
        ListRecentlyUpdatedAsync(TemplatesOf(coach), cancellationToken);

    public Task<MealPlan?> GetTemplateAsync(GymCoach coach, Guid id, CancellationToken cancellationToken = default) =>
        _dbContext.MealPlans
            .Include(m => m.Days)
            .Where(TemplatesOf(coach))
            .FirstOrDefaultAsync(m => m.Id == id, cancellationToken);

    private static Expression<Func<MealPlan, bool>> TemplatesOf(GymCoach coach) =>
        m => m.IsTemplate && m.TrainerId == coach.TrainerId && m.GymId == coach.GymId;

    public async Task AddAsync(MealPlan mealPlan, CancellationToken cancellationToken = default)
    {
        await _dbContext.MealPlans.AddAsync(mealPlan, cancellationToken);
    }

    public void Remove(MealPlan mealPlan) => _dbContext.MealPlans.Remove(mealPlan);

    private Task<List<MealPlan>> ListRecentlyUpdatedAsync(
        Expression<Func<MealPlan, bool>> predicate,
        CancellationToken cancellationToken) =>
        ReadOnlyPlansWithDays()
            .Where(predicate)
            .OrderByDescending(m => m.UpdatedAt)
            .ToListAsync(cancellationToken);

    private IQueryable<MealPlan> ReadOnlyPlansWithDays() =>
        _dbContext.MealPlans
            .AsNoTracking()
            .Include(m => m.Days);
}
