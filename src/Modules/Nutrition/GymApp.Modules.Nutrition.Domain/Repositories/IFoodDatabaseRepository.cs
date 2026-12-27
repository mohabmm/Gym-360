using GymApp.Modules.Nutrition.Domain.Entities;

namespace GymApp.Modules.Nutrition.Domain.Repositories;

public interface IFoodDatabaseRepository
{
    /// <summary>The foods members can log, by English name; a list of dozens, kept with the product.</summary>
    Task<List<FoodDatabase>> GetActiveAsync(CancellationToken cancellationToken = default);
}
