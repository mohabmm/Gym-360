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

    public async Task<List<FoodDatabase>> SearchAsync(string query, CancellationToken cancellationToken = default)
    {
        var q = _dbContext.FoodDatabaseItems
            .AsNoTracking()
            .Where(f => f.IsActive);

        if (!string.IsNullOrWhiteSpace(query))
        {
            q = q.Where(f => f.Name.Contains(query) || f.NameArabic.Contains(query));
        }

        return await q
            .OrderBy(f => f.Name)
            .ToListAsync(cancellationToken);
    }
}
