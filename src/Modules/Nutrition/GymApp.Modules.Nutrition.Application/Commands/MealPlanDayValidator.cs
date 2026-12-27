using FluentValidation;
using GymApp.Modules.Nutrition.Application.Diets;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Domain.Enums;

namespace GymApp.Modules.Nutrition.Application.Commands;

/// <summary>
/// What a sent day must have for the plan to be built from it: meals of a known type with a list
/// of foods. Anything else would stop the save with a server error.
/// </summary>
internal sealed class MealPlanDayValidator : AbstractValidator<MealPlanDayDto>
{
    public const string EachDayOnceMessage = "Each day of the week can be written once.";

    /// <summary>The client is shown one Saturday: a second one in the same plan would never be seen.</summary>
    public static bool EachDayOnce(List<MealPlanDayDto>? days) =>
        days is null || days.Select(day => day.DayOfWeek).Distinct().Count() == days.Count;

    public MealPlanDayValidator()
    {
        RuleFor(x => x.PlannedMeals).NotNull();
        RuleForEach(x => x.PlannedMeals).SetValidator(new PlannedMealValidator());
        RuleForEach(x => x.Alternatives).SetValidator(new PlannedMealValidator());
    }

    private sealed class PlannedMealValidator : AbstractValidator<PlannedMealDto>
    {
        public PlannedMealValidator()
        {
            RuleFor(x => x.MealType).Must(type => DietCatalogQueryHandler.Parse<MealType>(type) is not null)
                .WithMessage("The meal type is not recognised.");
            RuleFor(x => x.FoodItems).NotNull();
        }
    }
}
