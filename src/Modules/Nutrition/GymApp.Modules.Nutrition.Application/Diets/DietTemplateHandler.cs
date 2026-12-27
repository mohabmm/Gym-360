using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Application.Mappers;
using GymApp.Modules.Nutrition.Domain.Diet;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// The coach's own diet templates: listed, opened, seen in another size, written, changed and
/// deleted. No client is told, and the plans given from a template are not touched.
/// </summary>
internal sealed class DietTemplateHandler
    : IQueryHandler<ListDietTemplatesQuery, IReadOnlyList<DietTemplateDto>>,
      IQueryHandler<GetDietTemplateQuery, MealPlanDetailDto>,
      IQueryHandler<PreviewDietTemplateQuery, IReadOnlyList<MealPlanDayDto>>,
      ICommandHandler<CreateDietTemplateCommand, MealPlanDetailDto>,
      ICommandHandler<ChangeDietTemplateCommand, MealPlanDetailDto>,
      ICommandHandler<DeleteDietTemplateCommand, Guid>
{
    private readonly DietAccess _access;
    private readonly IMealPlanRepository _plans;
    private readonly INutritionUnitOfWork _unitOfWork;

    public DietTemplateHandler(DietAccess access, IMealPlanRepository plans, INutritionUnitOfWork unitOfWork)
    {
        _access = access;
        _plans = plans;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<IReadOnlyList<DietTemplateDto>>> Handle(ListDietTemplatesQuery request, CancellationToken cancellationToken)
    {
        var enabled = await _access.EnsureMealPlansAsync(request.Coach.GymId, cancellationToken);
        if (enabled.IsFailure)
            return Result.Failure<IReadOnlyList<DietTemplateDto>>(enabled.Error);
        var templates = await _plans.GetTemplatesAsync(new GymCoach(request.Coach.TrainerId, request.Coach.GymId), cancellationToken);
        return Result.Success<IReadOnlyList<DietTemplateDto>>(templates.Select(ToDto).ToList());
    }

    public async Task<Result<MealPlanDetailDto>> Handle(GetDietTemplateQuery request, CancellationToken cancellationToken)
    {
        var template = await FindAsync(request.Template, cancellationToken);
        return template.IsFailure
            ? Result.Failure<MealPlanDetailDto>(template.Error)
            : Result.Success(NutritionMapper.ToMealPlanDetailDto(template.Value));
    }

    public async Task<Result<IReadOnlyList<MealPlanDayDto>>> Handle(PreviewDietTemplateQuery request, CancellationToken cancellationToken)
    {
        var template = await FindAsync(request.Template, cancellationToken);
        if (template.IsFailure)
            return Result.Failure<IReadOnlyList<MealPlanDayDto>>(template.Error);
        return DietSizer.CanBe(template.Value, request.Calories)
            ? Result.Success<IReadOnlyList<MealPlanDayDto>>(NutritionMapper.ToMealPlanDetailDto(DietSizer.CopyOf(template.Value, request.Calories)).Days)
            : Result.Failure<IReadOnlyList<MealPlanDayDto>>(DietErrors.InvalidSize);
    }

    public async Task<Result<MealPlanDetailDto>> Handle(CreateDietTemplateCommand request, CancellationToken cancellationToken)
    {
        var enabled = await _access.EnsureMealPlansAsync(request.Coach.GymId, cancellationToken);
        if (enabled.IsFailure)
            return Result.Failure<MealPlanDetailDto>(enabled.Error);
        var template = WrittenDiet.ToPlan(request.Coach, request.Diet, isTemplate: true);
        await _plans.AddAsync(template, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(NutritionMapper.ToMealPlanDetailDto(template));
    }

    public async Task<Result<MealPlanDetailDto>> Handle(ChangeDietTemplateCommand request, CancellationToken cancellationToken)
    {
        var found = await FindAsync(request.Template, cancellationToken);
        if (found.IsFailure)
            return Result.Failure<MealPlanDetailDto>(found.Error);
        var template = found.Value;
        template.UpdateDetails(WrittenDiet.DetailsOf(request.Diet));
        template.ReplaceDays(WrittenDiet.DaysOf(template.Id, request.Diet));
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(NutritionMapper.ToMealPlanDetailDto(template));
    }

    public async Task<Result<Guid>> Handle(DeleteDietTemplateCommand request, CancellationToken cancellationToken)
    {
        var template = await FindAsync(request.Template, cancellationToken);
        if (template.IsFailure)
            return Result.Failure<Guid>(template.Error);
        _plans.Remove(template.Value);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(template.Value.Id);
    }

    private Task<Result<MealPlan>> FindAsync(DietTemplateRef template, CancellationToken cancellationToken) =>
        _access.FindTemplateAsync(template, _plans, cancellationToken);

    private static DietTemplateDto ToDto(MealPlan template) => new(
        template.Id,
        template.Name,
        template.Description,
        DietSizer.CaloriesOf(template),
        template.Days.Select(d => d.PlannedMeals.Count).DefaultIfEmpty(0).Max(),
        DietSizer.RangeOf(template),
        template.Days.SelectMany(d => d.PlannedMeals).SelectMany(m => m.FoodItems).Any(DietPortions.IsTyped));
}
