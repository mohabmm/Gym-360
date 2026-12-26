using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.ValueObjects;
using static GymApp.Tests.Domain.Training.Plans.PlanSamples;

namespace GymApp.Tests.Domain.Training.Plans;

/// <summary>What a coach may write in a plan: each row changes one thing in a good plan and says if it is accepted.</summary>
public class PlanRulesTests
{
    private static readonly PlanExercise Squat = Exercise("Squat");
    private static readonly PlanExercise Plank = Exercise("Plank", reps: null, seconds: 45);

    private static string Text(int length) => new('x', length);

    private static bool Accepts(PlanDocument document) => PlanDocumentRules.Validate(document).IsSuccess;

    public static TheoryData<string, PlanExercise, bool> Exercises => new()
    {
        { "one light set", Squat with { Sets = 1, TargetWeightKg = 0, RestSeconds = 0, Rpe = 1 }, true },
        { "the most of everything", Squat with { Name = Text(200), Sets = 20, Reps = Text(20), RestSeconds = 900, TargetWeightKg = 500, Rpe = 10, Notes = Text(500) }, true },
        { "one second", Plank with { Seconds = 1 }, true },
        { "one hour", Plank with { Seconds = 3600 }, true },
        { "http link", Squat with { VideoUrl = "http://example.com/squat" }, true },
        { "https link", Squat with { VideoUrl = "https://example.com/squat" }, true },
        { "no name", Squat with { Name = " " }, false },
        { "name too long", Squat with { Name = Text(201) }, false },
        { "no sets", Squat with { Sets = 0 }, false },
        { "21 sets", Squat with { Sets = 21 }, false },
        { "reps too long", Squat with { Reps = Text(21) }, false },
        { "no time", Plank with { Seconds = 0 }, false },
        { "over an hour", Plank with { Seconds = 3601 }, false },
        { "negative rest", Squat with { RestSeconds = -1 }, false },
        { "rest too long", Squat with { RestSeconds = 901 }, false },
        { "negative weight", Squat with { TargetWeightKg = -1 }, false },
        { "over 500 kg", Squat with { TargetWeightKg = 500.5m }, false },
        { "effort 0", Squat with { Rpe = 0 }, false },
        { "effort 11", Squat with { Rpe = 10.5m }, false },
        { "notes too long", Squat with { Notes = Text(501) }, false },
        { "link too long", Squat with { VideoUrl = "https://example.com/" + Text(500) }, false },
        { "not a web link", Squat with { VideoUrl = "ftp://example.com/squat" }, false },
    };

    [Theory]
    [MemberData(nameof(Exercises))]
    public void An_exercise(string name, PlanExercise exercise, bool accepted) =>
        Accepts(OneWeek(Day("Day A", exercise))).Should().Be(accepted, name);

    [Theory]
    [InlineData(1, 1, 1, true)]
    [InlineData(52, 7, 30, true)]
    [InlineData(53, 1, 1, false)]
    [InlineData(1, 8, 1, false)]
    [InlineData(1, 1, 31, false)]
    [InlineData(1, 0, 1, false)]
    public void Weeks_days_and_exercises_have_a_most(int weeks, int days, int exercises, bool accepted)
    {
        var day = Day("Day A", Enumerable.Repeat(Squat, exercises).ToArray());
        var document = PlanDocument.Of(Enumerable.Range(1, weeks)
            .Select(w => new PlanWeek { Week = w, Days = Enumerable.Repeat(day, days).ToList() }));

        Accepts(document).Should().Be(accepted);
    }

    // One empty week in the middle is as wrong as an empty plan.
    [Fact]
    public void Every_week_needs_a_day_and_every_day_a_name()
    {
        var full = new PlanWeek { Week = 1, Days = [Day("Day A", Squat)] };

        Accepts(PlanDocument.Of([full, new PlanWeek { Week = 2, Days = [] }])).Should().BeFalse();
        Accepts(OneWeek(Day(Text(200), Squat))).Should().BeTrue();
        Accepts(OneWeek(Day(Text(201), Squat))).Should().BeFalse();
        Accepts(OneWeek(Day("  ", Squat))).Should().BeFalse();
    }

    // The Arabic name was never checked: a long one passed and then the whole plan failed to save,
    // and a long Arabic day name stopped the session done on that day from being counted.
    [Fact]
    public void Arabic_names_and_the_written_goal_have_the_same_limit_as_the_english_name()
    {
        PlanContent Draft(string? nameAr = null, string? goal = "Marathon") =>
            new() { Name = "Plan", NameAr = nameAr, Goal = PlanGoal.Other, GoalText = goal, Document = FullBodyWeek() };

        PlanContent.Create(Draft(new string('خ', 200), Text(200))).IsSuccess.Should().BeTrue();
        PlanContent.Create(Draft(new string('خ', 201))).IsFailure.Should().BeTrue();
        PlanContent.Create(Draft(goal: Text(201))).IsFailure.Should().BeTrue();
        Accepts(OneWeek(Day("Day A", Squat) with { TitleAr = new string('ي', 201) })).Should().BeFalse();
    }

    [Fact]
    public void A_plan_needs_a_name_and_drops_a_goal_text_nobody_asked_for()
    {
        Validate("  ", PlanGoal.GeneralFitness, null, FullBodyWeek()).IsFailure.Should().BeTrue();
        Validate(Text(200), PlanGoal.GeneralFitness, null, FullBodyWeek()).IsSuccess.Should().BeTrue();
        Validate(Text(201), PlanGoal.GeneralFitness, null, FullBodyWeek()).IsFailure.Should().BeTrue();
        Validate("Plan", PlanGoal.GeneralFitness, "Marathon", FullBodyWeek()).Value.GoalText.Should().BeNull();
    }

    // Weeks can differ; "days a week" is the busiest one, which is what the week's target counts to.
    [Fact]
    public void Days_a_week_is_the_busiest_week()
    {
        var plan = PlanDocument.Of([
            new PlanWeek { Week = 1, Days = [Day("A", Squat)] },
            new PlanWeek { Week = 2, Days = [Day("A", Squat), Day("B", Squat), Day("C", Squat)] },
        ]);

        Content(plan).DaysPerWeek.Should().Be(3);
    }

    [Fact]
    public void Repeating_week_one_starts_from_the_first_week_even_when_sent_out_of_order()
    {
        var sent = PlanDocument.Of([
            new PlanWeek { Week = 2, Days = [Day("Second", Squat)] },
            new PlanWeek { Week = 1, Days = [Day("First", Squat)] },
        ]);

        sent.CopyFirstWeekToAll(3).Sequence().Select(d => d.Title).Should().Equal("First", "First", "First");
        sent.CopyFirstWeekToAll(1).DurationWeeks.Should().Be(1);
        sent.Normalized().Sequence().Select(d => d.Title).Should().Equal("First", "Second");
    }

    // A one-week limit is broken by one full week as much as by all of them.
    [Fact]
    public void Every_week_of_a_limited_plan_must_fit()
    {
        PlanWeek Week(int number, int days) => new() { Week = number, Days = Enumerable.Range(0, days).Select(i => Day($"{i}", Squat)).ToList() };

        PlanLimitRules.Fits(TrainingPlanLimit.FourWeekPlan, PlanDocument.Of([Week(1, 7), Week(2, 1)])).Should().BeTrue();
        PlanLimitRules.Fits(TrainingPlanLimit.FourWeekPlan, PlanDocument.Of([Week(1, 3), Week(2, 0)])).Should().BeFalse();
    }

    [Theory]
    [InlineData(UnlockLength.OneWeek, TrainingPlanLimit.OneWeek)]
    [InlineData(UnlockLength.ThirtyDays, TrainingPlanLimit.ThirtyDays)]
    public void The_staff_open_exactly_the_length_they_chose(UnlockLength chosen, TrainingPlanLimit given) =>
        PlanLimitRules.For(chosen).Should().Be(given);
}
