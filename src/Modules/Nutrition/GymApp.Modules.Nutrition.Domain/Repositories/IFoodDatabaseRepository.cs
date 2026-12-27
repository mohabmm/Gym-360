using GymApp.Modules.Nutrition.Domain.Entities;

namespace GymApp.Modules.Nutrition.Domain.Repositories;

public interface IFoodDatabaseRepository
{
    Task<List<FoodDatabase>> SearchAsync(string query, CancellationToken cancellationToken = default);
}
