using GymApp.Common.Application.Text;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Application.Mappers;
using GymApp.Modules.Nutrition.Domain.Repositories;

namespace GymApp.Modules.Nutrition.Application.Queries.SearchFoodDatabase;

internal sealed class SearchFoodDatabaseQueryHandler
    : IQueryHandler<SearchFoodDatabaseQuery, PagedResponse<FoodDatabaseItemDto>>
{
    private readonly IFoodDatabaseRepository _foodDatabaseRepository;

    public SearchFoodDatabaseQueryHandler(IFoodDatabaseRepository foodDatabaseRepository)
    {
        _foodDatabaseRepository = foodDatabaseRepository;
    }

    public async Task<Result<PagedResponse<FoodDatabaseItemDto>>> Handle(
        SearchFoodDatabaseQuery request,
        CancellationToken cancellationToken)
    {
        var found = await FindAsync(new FoodSearch(request.Query), cancellationToken);

        int totalCount = found.Count;
        int totalPages = (int)Math.Ceiling((double)totalCount / request.PageSize);

        var pagedItems = found
            .Skip((request.Page - 1) * request.PageSize)
            .Take(request.PageSize)
            .ToList();

        var response = new PagedResponse<FoodDatabaseItemDto>(
            pagedItems,
            request.Page,
            request.PageSize,
            totalCount,
            totalPages);

        return Result.Success(response);
    }

    /// <summary>The gym's own foods first, then the everyday ones it has no entry of its own for.</summary>
    private async Task<List<FoodDatabaseItemDto>> FindAsync(FoodSearch search, CancellationToken cancellationToken)
    {
        var own = await _foodDatabaseRepository.GetActiveAsync(cancellationToken);
        return own.Select(NutritionMapper.ToFoodDatabaseItemDto)
            .Concat(EverydayFoods.All)
            .DistinctBy(food => SearchText.Fold(food.NameArabic))
            .Where(search.Finds)
            .ToList();
    }
}
