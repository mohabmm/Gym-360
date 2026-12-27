using FluentValidation;
using GymApp.Modules.Progress.Application.Commands.LogBodyMetric;
using GymApp.Modules.Progress.Application.Commands.LogBodyMetricForClient;
using GymApp.Modules.Training.Application.Commands.CreateExercise;
using GymApp.Modules.Training.Application.Commands.CreateProgram;
using GymApp.Modules.Training.Application.Commands.LogWorkout;
using GymApp.Modules.Training.Application.DTOs;

namespace GymApp.Tests.Application.Validators;

/// <summary>
/// A choice from a list (a weight unit, a muscle, a day) is one of the list. "99" used to pass as a
/// choice nobody can read back, and a weight in an unknown unit was saved as that many kilos.
/// </summary>
public sealed class NamesNotNumbersTests
{
    private static readonly Guid Id = Guid.NewGuid();
    private static readonly DateOnly Today = DateOnly.FromDateTime(DateTime.UtcNow);
    private static readonly string[] NotOnTheList = ["99", "Banana"];

    private static bool Accepts<T>(IValidator<T> validator, T command) => validator.Validate(command).IsValid;

    /// <summary>The good request passes; the same one with a choice that is not on the list does not.</summary>
    private static void RefusesUnknown<T>(IValidator<T> validator, T good, Func<string, T> choosing)
    {
        Accepts(validator, good).Should().BeTrue();
        NotOnTheList.Where(choice => Accepts(validator, choosing(choice))).Should().BeEmpty();
    }

    private static readonly LogBodyMetricCommand MemberWeight = new(Id, Id, Today, 92, "kg", null, null, "SelfReported", Id, null);
    private static readonly LogBodyMetricForClientCommand CoachWeight = new(Id, Id, Id, Today, 92, "Kg", null, null, null);

    [Fact]
    public void The_unit_of_a_weight_the_member_logs() =>
        RefusesUnknown(new LogBodyMetricCommandValidator(), MemberWeight, unit => MemberWeight with { WeightUnit = unit });

    [Fact]
    public void Where_a_weight_came_from() =>
        RefusesUnknown(new LogBodyMetricCommandValidator(), MemberWeight, source => MemberWeight with { Source = source });

    [Fact]
    public void The_unit_of_a_weight_the_coach_takes() =>
        RefusesUnknown(new LogBodyMetricForClientCommandValidator(), CoachWeight, unit => CoachWeight with { WeightUnit = unit });

    // 400 "lb" was checked as pounds and then saved as 400 kg.
    [Fact]
    public void Pounds_are_written_lbs_and_no_unit_means_kilos()
    {
        var validator = new LogBodyMetricCommandValidator();

        Accepts(validator, MemberWeight with { Weight = 400, WeightUnit = "lbs" }).Should().BeTrue();
        Accepts(validator, MemberWeight with { Weight = 400, WeightUnit = "lb" }).Should().BeFalse();
        Accepts(validator, MemberWeight with { WeightUnit = null }).Should().BeTrue();
    }

    private static readonly LogSetDto Set = new(Id, 1, 10, 60, "kg", null, true, null);
    private static readonly LogWorkoutCommand Workout = new(Id, Id, Id, Today, DateTime.UtcNow, null, null, null, [Set], null);

    [Fact]
    public void The_unit_of_a_set()
    {
        RefusesUnknown(new LogWorkoutCommandValidator(), Workout, unit => Workout with { Sets = [Set, Set with { WeightUnit = unit }] });

        Accepts(new LogWorkoutCommandValidator(), Workout with { Sets = [Set with { WeightUnit = null! }] })
            .Should().BeTrue("a plank has no weight, so no unit");
    }

    private static readonly CreateExerciseCommand Bench =
        new("Bench press", null, null, null, null, ["Chest"], "barbell", "Strength", "GymSpecific", Id, Id);

    [Fact]
    public void The_muscles_kit_kind_and_owner_of_a_new_exercise()
    {
        var validator = new CreateExerciseCommandValidator();

        RefusesUnknown(validator, Bench, muscle => Bench with { MuscleGroups = ["Chest", muscle] });
        RefusesUnknown(validator, Bench, kit => Bench with { Equipment = kit });
        RefusesUnknown(validator, Bench, kind => Bench with { Category = kind });
        RefusesUnknown(validator, Bench, scope => Bench with { Scope = scope });
    }

    private static CreateProgramCommand ProgramOn(string day) =>
        new(Id, Id, "Four weeks", null, null, 4, [new ProgramWeekDto(1, null, [new ProgramDayWorkoutDto(day, Id)])], false);

    [Fact]
    public void The_day_of_a_program() => RefusesUnknown(new CreateProgramCommandValidator(), ProgramOn("saturday"), ProgramOn);
}
