using FluentValidation;
using GymApp.Modules.Training.Application.DTOs;

namespace GymApp.Modules.Training.Application.Commands.CreateWorkout;

/// <summary>One exercise of a workout, whether the coach is writing it or changing it.</summary>
internal sealed class WorkoutExerciseValidator : AbstractValidator<WorkoutExerciseDto>
{
    public WorkoutExerciseValidator()
    {
        RuleFor(e => e.Sets)
            .GreaterThan(0).WithMessage("Sets must be greater than 0.");

        // Reps is intentionally a string to support rep schemes that aren't a single
        // integer: fixed counts ("10"), ranges ("8-12"), AMRAP ("AMRAP"), and
        // time-based prescriptions ("30s"). Validation guards length + shape.
        RuleFor(e => e.Reps)
            .NotEmpty().WithMessage("Reps value is required.")
            .MaximumLength(50);
        RuleFor(e => e.Notes).MaximumLength(500);
    }
}
