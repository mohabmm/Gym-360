using FluentValidation;
using GymApp.Modules.Training.Domain.Enums;

namespace GymApp.Modules.Training.Application.Commands.LogWorkout;

internal sealed class LogWorkoutCommandValidator : AbstractValidator<LogWorkoutCommand>
{
    public LogWorkoutCommandValidator()
    {
        RuleFor(x => x.UserId).NotEmpty();
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.Date).NotEmpty();
        RuleFor(x => x.StartedAt).NotEmpty();
        RuleFor(x => x.Sets).NotEmpty().WithMessage("At least one set is required.");
        // No unit is kilos; an unknown one is not, or 100 pounds would be kept as 100 kg.
        RuleForEach(x => x.Sets)
            .NotNull()
            .Must(set => string.IsNullOrEmpty(set?.WeightUnit) || IsWeightUnit(set.WeightUnit))
            .WithMessage("The weight unit must be Kg or Lbs.")
            .ChildRules(set => set.RuleFor(s => s.Notes).MaximumLength(500));
        RuleFor(x => x.PerceivedExertion)
            .InclusiveBetween(1, 10).When(x => x.PerceivedExertion.HasValue)
            .WithMessage("Perceived exertion must be between 1 and 10.");
        RuleFor(x => x.DurationMinutes)
            .GreaterThan(0).When(x => x.DurationMinutes.HasValue);
        RuleFor(x => x.Notes).MaximumLength(1000);
    }

    private static bool IsWeightUnit(string name) =>
        Enum.TryParse<WeightUnit>(name, ignoreCase: true, out var unit) && Enum.IsDefined(unit);
}
