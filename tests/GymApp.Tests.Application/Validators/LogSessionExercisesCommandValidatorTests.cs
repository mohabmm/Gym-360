using GymApp.Modules.Scheduling.Application.Commands.LogSessionExercises;
using GymApp.Modules.Scheduling.Application.Commands.UpdateSessionExerciseLog;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Application.Validators;

/// <summary>What a coach may log for an exercise: null in the table means it is accepted.</summary>
public sealed class LogSessionExercisesCommandValidatorTests
{
    private static readonly ExerciseLogItem Bench = new(null, "Bench", "بنش", 0, 3, "10", 60m, "Elbows in");

    private static ExerciseSetEntry[] Sets(int count) => Enumerable.Repeat(new ExerciseSetEntry(10, 20m, null), count).ToArray();

    private static string Text(int length) => new('x', length);

    private static string[] Problems(LogSessionExercisesCommand command) =>
        new LogSessionExercisesCommandValidator().Validate(command).Errors.Select(e => e.PropertyName).Distinct().ToArray();

    private static LogSessionExercisesCommand Log(params ExerciseLogItem[] items) => new(Guid.NewGuid(), Guid.NewGuid(), items, "Push Day");

    public static TheoryData<string, ExerciseLogItem, string?> Items => new()
    {
        { "three sets of ten", Bench, null },
        { "bodyweight typed as 0 kg", Bench with { Weight = 0m }, null },
        { "ten sets written one by one, no summary", Bench with { Sets = 0, Reps = "", SetEntries = Sets(10) }, null },
        { "empty set list still needs reps", Bench with { Reps = "", SetEntries = [] }, "Reps" },
        { "empty set list still needs a set count", Bench with { Sets = 0, SetEntries = [] }, "Sets" },
        { "no name", Bench with { ExerciseName = "" }, "ExerciseName" },
        { "name too long", Bench with { ExerciseName = Text(201) }, "ExerciseName" },
        { "Arabic name too long", Bench with { ExerciseNameAr = Text(201) }, "ExerciseNameAr" },
        { "reps too long", Bench with { Reps = Text(51) }, "Reps" },
        { "negative weight", Bench with { Weight = -1m }, "Weight" },
        { "note too long", Bench with { Notes = Text(1001) }, "Notes" },
        { "unknown measure", Bench with { Measure = (ExerciseMeasure)7 }, "Measure" },
        { "negative position", Bench with { OrderIndex = -1 }, "OrderIndex" },
        { "full target", Bench with { Target = new ExerciseTarget(50, "10", 500m, 999) }, null },
        { "target sets", Bench with { Target = new ExerciseTarget(51, null, null) }, "Target.Sets" },
        { "target reps", Bench with { Target = new ExerciseTarget(null, Text(51), null) }, "Target.Reps" },
        { "target weight", Bench with { Target = new ExerciseTarget(null, null, 501m) }, "Target.Weight" },
        { "target seconds", Bench with { Target = new ExerciseTarget(null, null, null, 0) }, "Target.Seconds" },
        { "set note too long", Bench with { SetEntries = [new(10, 20m, null, Text(201))] }, "SetEntries[0].Note" },
        { "hold with too much weight", Bench with { Measure = ExerciseMeasure.Time, SetEntries = [new(null, 501m, 30)] }, "SetEntries[0].Weight" },
    };

    [Theory]
    [MemberData(nameof(Items))]
    public void An_exercise(string name, ExerciseLogItem item, string? field) =>
        Problems(Log(item)).Should().Equal(field is null ? [] : [$"Items[0].{field}"], name);

    [Theory]
    [MemberData(nameof(Items))]
    public void Correcting_an_exercise_later_has_the_same_rules(string name, ExerciseLogItem item, string? field)
    {
        var edit = new UpdateSessionExerciseLogCommand(
            Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), item.ExerciseId, item.ExerciseName, item.ExerciseNameAr, item.OrderIndex,
            item.Sets, item.Reps, item.Weight, item.Notes, item.Target, item.Measure, item.SetEntries);

        new UpdateSessionExerciseLogCommandValidator().Validate(edit).Errors.Select(e => e.PropertyName).Distinct()
            .Should().Equal(field is null ? [] : [field], name);
    }

    [Fact]
    public void The_request_names_the_session_and_coach_and_has_exercises()
    {
        var log = Log(Bench);

        Problems(log with { SessionId = Guid.Empty }).Should().Equal("SessionId");
        Problems(log with { TrainerId = Guid.Empty }).Should().Equal("TrainerId");
        Problems(log with { DayLabel = Text(41) }).Should().Equal("DayLabel");
        Problems(log with { Items = [] }).Should().Equal("Items");
    }

    // A request with no list at all used to crash the server instead of saying what is missing.
    [Fact]
    public void A_request_with_no_exercise_list_is_refused_not_a_crash() =>
        Problems(Log(Bench) with { Items = null! }).Should().Equal("Items");
}
