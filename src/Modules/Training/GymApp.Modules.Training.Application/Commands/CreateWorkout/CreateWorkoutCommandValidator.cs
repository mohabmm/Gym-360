using FluentValidation;

namespace GymApp.Modules.Training.Application.Commands.CreateWorkout;

internal sealed class CreateWorkoutCommandValidator : AbstractValidator<CreateWorkoutCommand>
{
    public CreateWorkoutCommandValidator()
    {
        RuleFor(x => x.TrainerId).NotEmpty();
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(200);
        RuleFor(x => x.NameAr).MaximumLength(200);
        RuleFor(x => x.Description).MaximumLength(1000);
        RuleFor(x => x.Exercises).NotEmpty().WithMessage("At least one exercise is required.");
        RuleFor(x => x.EstimatedDuration)
            .GreaterThan(0).When(x => x.EstimatedDuration.HasValue)
            .WithMessage("Estimated duration must be greater than 0.");

        RuleForEach(x => x.Exercises).SetValidator(new WorkoutExerciseValidator());
    }
}
