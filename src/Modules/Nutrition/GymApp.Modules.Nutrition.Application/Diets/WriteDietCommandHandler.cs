using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Application.DTOs;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// The coach writes a client's diet meal by meal, or changes the one they follow: every food with
/// its amount, an optional swap and note per meal, on the days they chose.
/// </summary>
internal sealed class WriteDietCommandHandler
    : ICommandHandler<WriteDietCommand, MealPlanDetailDto>,
      IQueryHandler<ListDietFoodsQuery, IReadOnlyList<DietFoodDto>>
{
    private static readonly IReadOnlyList<DietFoodDto> Foods = DietFoods.All.Select(ToDto).ToList();

    private readonly DietAccess _access;
    private readonly DietGiver _giver;

    public WriteDietCommandHandler(DietAccess access, DietGiver giver)
    {
        _access = access;
        _giver = giver;
    }

    public async Task<Result<MealPlanDetailDto>> Handle(WriteDietCommand request, CancellationToken cancellationToken)
    {
        var allowed = await _access.EnsureCoachOfAsync(request.Coach, request.ClientId, cancellationToken);
        return allowed.IsFailure
            ? Result.Failure<MealPlanDetailDto>(allowed.Error)
            : await _giver.GiveAsync(WrittenDiet.ToPlan(request.Coach, request.Diet, isTemplate: false), request.ClientId, request.Diet.IsEdit, cancellationToken);
    }

    public async Task<Result<IReadOnlyList<DietFoodDto>>> Handle(ListDietFoodsQuery request, CancellationToken cancellationToken)
    {
        var enabled = await _access.EnsureMealPlansAsync(request.GymId, cancellationToken);
        return enabled.IsFailure
            ? Result.Failure<IReadOnlyList<DietFoodDto>>(enabled.Error)
            : Result.Success(Foods);
    }

    private static DietFoodDto ToDto(DietFood f) => new(
        f.NameAr, f.NameEn, f.Serving.Unit, f.Serving.Per, f.Serving.Step, f.Usual,
        f.Macros.Calories, f.Macros.Protein, f.Macros.Carbs, f.Macros.Fat);
}
