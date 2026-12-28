using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Infrastructure.Persistence;
using GymApp.Modules.Nutrition.Infrastructure.Persistence.Seed;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Nutrition.Infrastructure.Repositories;

internal sealed class FoodDatabaseRepository : IFoodDatabaseRepository
{
    /// <summary>
    /// What a gym that saved no foods of its own offers: only the demo gym's table is ever filled,
    /// so members of every other gym searched an empty one.
    /// </summary>
    private static readonly IReadOnlyList<FoodDatabase> BuiltIn = EgyptianFoodSeedData.GetAll();

    private readonly NutritionDbContext _dbContext;

    public FoodDatabaseRepository(NutritionDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<FoodDatabase>> GetActiveAsync(CancellationToken cancellationToken = default)
    {
        var saved = await _dbContext.FoodDatabaseItems
            .AsNoTracking()
            .ToListAsync(cancellationToken);

        return (saved.Count > 0 ? saved : BuiltIn).Where(f => f.IsActive).OrderBy(f => f.Name).ToList();
    }
}
