using FluentValidation;

namespace GymApp.Modules.Nutrition.Application.Commands.UpdateMealPlan;

internal sealed class UpdateMealPlanCommandValidator : AbstractValidator<UpdateMealPlanCommand>
{
    public UpdateMealPlanCommandValidator()
    {
        RuleFor(x => x.MealPlanId).NotEmpty();
        RuleFor(x => x.Name).MaximumLength(200).When(x => x.Name is not null);
        RuleFor(x => x.Description).MaximumLength(2000).When(x => x.Description is not null);
        RuleFor(x => x.DailyCalorieTarget).GreaterThan(0).When(x => x.DailyCalorieTarget.HasValue);
        // Days that are sent take the place of the old ones, so none would leave the client nothing to eat.
        RuleFor(x => x.Days).NotEmpty().When(x => x.Days is not null);
        RuleFor(x => x.Days).Must(MealPlanDayValidator.EachDayOnce).WithMessage(MealPlanDayValidator.EachDayOnceMessage);
        RuleForEach(x => x.Days).SetValidator(new MealPlanDayValidator());
    }
}
