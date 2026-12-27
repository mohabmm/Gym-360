using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Nutrition.Infrastructure.Repositories;

internal sealed class FoodDatabaseRepository : IFoodDatabaseRepository
{
    private readonly NutritionDbContext _dbContext;

    public FoodDatabaseRepository(NutritionDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public Task<List<FoodDatabase>> GetActiveAsync(CancellationToken cancellationToken = default) =>
        _dbContext.FoodDatabaseItems
            .AsNoTracking()
            .Where(f => f.IsActive)
            .OrderBy(f => f.Name)
            .ToListAsync(cancellationToken);
}
