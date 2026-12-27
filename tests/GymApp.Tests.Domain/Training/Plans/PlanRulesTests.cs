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

    public static TheoryData<PlanExercise> GoodExercises => new()
    {
        Squat with { Sets = 1, TargetWeightKg = 0, RestSeconds = 0, Rpe = 1 }, // one light set
        Squat with { Name = Text(200), Sets = 20, Reps = Text(20), RestSeconds = 900, TargetWeightKg = 500, Rpe = 10, Notes = Text(500) }, // the most of everything
        Plank with { Seconds = 1 }, // one second
        Plank with { Seconds = 3600 }, // one hour
        Squat with { VideoUrl = "http://example.com/squat" }, // http link
        Squat with { VideoUrl = "https://example.com/squat" }, // https link
    };

    [Theory]
    [MemberData(nameof(GoodExercises))]
    public void An_exercise_within_the_limits_is_accepted(PlanExercise exercise) => Accepts(OneWeek(Day("Day A", exercise))).Should().BeTrue();

    public static TheoryData<PlanExercise> WrongExercises => new()
    {
        Squat with { Name = " " }, // no name
        Squat with { Name = Text(201) }, // name too long
        Squat with { Sets = 0 }, // no sets
        Squat with { Sets = 21 }, // 21 sets
        Squat with { Reps = Text(21) }, // reps too long
        Plank with { Seconds = 0 }, // no time
        Plank with { Seconds = 3601 }, // over an hour
        Squat with { RestSeconds = -1 }, // negative rest
        Squat with { RestSeconds = 901 }, // rest too long
        Squat with { TargetWeightKg = -1 }, // negative weight
        Squat with { TargetWeightKg = 500.5m }, // over 500 kg
        Squat with { Rpe = 0 }, // effort 0
        Squat with { Rpe = 10.5m }, // effort 11
        Squat with { Notes = Text(501) }, // notes too long
        Squat with { VideoUrl = "https://example.com/" + Text(500) }, // link too long
        Squat with { VideoUrl = "ftp://example.com/squat" }, // not a web link
    };

    [Theory]
    [MemberData(nameof(WrongExercises))]
    public void An_exercise_over_a_limit_is_refused(PlanExercise exercise) => Accepts(OneWeek(Day("Day A", exercise))).Should().BeFalse();

    /// <summary>A plan of that many weeks, each with that many days of that many exercises.</summary>
    public sealed record Size(int Weeks, int Days, int Exercises)
    {
        internal PlanDocument Plan()
        {
            var day = Day("Day A", Enumerable.Repeat(Squat, Exercises).ToArray());
            return PlanDocument.Of(Enumerable.Range(1, Weeks)
                .Select(w => new PlanWeek { Week = w, Days = Enumerable.Repeat(day, Days).ToList() }));
        }
    }

    public static TheoryData<Size> SizesThatFit => new() { new Size(1, 1, 1), new Size(52, 7, 30) };

    [Theory]
    [MemberData(nameof(SizesThatFit))]
    public void Up_to_52_weeks_7_days_and_30_exercises_are_accepted(Size size) => Accepts(size.Plan()).Should().BeTrue();

    public static TheoryData<Size> SizesTooBig => new() { new Size(53, 1, 1), new Size(1, 8, 1), new Size(1, 1, 31), new Size(1, 0, 1) };

    [Theory]
    [MemberData(nameof(SizesTooBig))]
    public void One_more_week_day_or_exercise_or_no_day_is_refused(Size size) => Accepts(size.Plan()).Should().BeFalse();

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
        var draft = new PlanContent { Name = "Plan", Goal = PlanGoal.Other, GoalText = "Marathon", Document = FullBodyWeek() };

        PlanContent.Create(draft with { NameAr = new string('خ', 200), GoalText = Text(200) }).IsSuccess.Should().BeTrue();
        PlanContent.Create(draft with { NameAr = new string('خ', 201) }).IsFailure.Should().BeTrue();
        PlanContent.Create(draft with { GoalText = Text(201) }).IsFailure.Should().BeTrue();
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
        var day = Day("A", Squat);
        var full = new PlanWeek { Week = 1, Days = [day, day, day, day, day, day, day] };
        var next = new PlanWeek { Week = 2, Days = [day] };

        PlanLimitRules.Fits(TrainingPlanLimit.FourWeekPlan, PlanDocument.Of([full, next])).Should().BeTrue();
        PlanLimitRules.Fits(TrainingPlanLimit.FourWeekPlan, PlanDocument.Of([full with { Days = [day, day, day] }, next with { Days = [] }])).Should().BeFalse();
    }

    [Theory]
    [InlineData(UnlockLength.OneWeek, TrainingPlanLimit.OneWeek)]
    [InlineData(UnlockLength.ThirtyDays, TrainingPlanLimit.ThirtyDays)]
    public void The_staff_open_exactly_the_length_they_chose(UnlockLength chosen, TrainingPlanLimit given) =>
        PlanLimitRules.For(chosen).Should().Be(given);
}
