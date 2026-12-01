using FluentAssertions;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.ValueObjects;
using Xunit;
using static GymApp.Tests.Domain.Training.Plans.PlanSamples;

namespace GymApp.Tests.Domain.Training.Plans;

/// <summary>Plan lengths with pt.starter_plan off: one week by default, 3 days and 4 weeks behind flags.</summary>
public class PlanLengthTests
{
    private static readonly DateOnly Start = new(2026, 11, 24);

    private static PlanDocument Plan(int weeks, int days) =>
        OneWeek(Enumerable.Range(1, days).Select(i => Day($"Day {i}", Exercise("Squat"))).ToArray()).CopyFirstWeekToAll(weeks);

    [Theory]
    [InlineData(PlanLength.ThreeDays, TrainingPlanLimit.ThreeDayPlan)]
    [InlineData(PlanLength.OneWeek, TrainingPlanLimit.WeekPlan)]
    [InlineData(PlanLength.FourWeeks, TrainingPlanLimit.FourWeekPlan)]
    public void Each_length_has_its_own_limit(PlanLength length, TrainingPlanLimit limit)
    {
        PlanLimitRules.For(length).Should().Be(limit);
    }

    [Theory]
    [InlineData(TrainingPlanLimit.ThreeDayPlan, 1, 3, true)]
    [InlineData(TrainingPlanLimit.ThreeDayPlan, 1, 4, false)]
    [InlineData(TrainingPlanLimit.ThreeDayPlan, 2, 3, false)]
    [InlineData(TrainingPlanLimit.WeekPlan, 1, 7, true)]
    [InlineData(TrainingPlanLimit.WeekPlan, 2, 3, false)]
    [InlineData(TrainingPlanLimit.FourWeekPlan, 4, 7, true)]
    [InlineData(TrainingPlanLimit.FourWeekPlan, 5, 3, false)]
    [InlineData(TrainingPlanLimit.FourWeekPlan, 12, 3, false)]
    public void Content_must_fit_the_length(TrainingPlanLimit limit, int weeks, int days, bool fits)
    {
        PlanLimitRules.Fits(limit, Plan(weeks, days)).Should().Be(fits);
    }

    [Theory]
    [InlineData(TrainingPlanLimit.ThreeDayPlan, 3, 1, 26)]
    [InlineData(TrainingPlanLimit.WeekPlan, 7, 1, 30)]
    [InlineData(TrainingPlanLimit.FourWeekPlan, 28, 4, 21)]
    public void A_plan_ends_on_its_last_day(TrainingPlanLimit limit, int lengthDays, int maxWeeks, int lastDayOfMonth)
    {
        PlanLimitRules.LengthDays(limit).Should().Be(lengthDays);
        PlanLimitRules.MaxWeeks(limit).Should().Be(maxWeeks);
        var month = limit == TrainingPlanLimit.FourWeekPlan ? 12 : 11;
        var plan = TrainingPlan.Assign(
            new PlanAssignment(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Start, null, limit),
            Content(Plan(1, 3)));

        plan.EndsOn.Should().Be(new DateOnly(2026, month, lastDayOfMonth));
        plan.HasEndedOn(new DateOnly(2026, month, lastDayOfMonth).AddDays(1)).Should().BeTrue();
    }

    [Fact]
    public void Editing_a_one_week_plan_to_four_weeks_is_refused()
    {
        var plan = TrainingPlan.Assign(
            new PlanAssignment(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Start, null, TrainingPlanLimit.WeekPlan),
            Content(Plan(1, 3)));

        plan.Revise(Content(Plan(4, 3)), plan.TrainerId, null).IsFailure.Should().BeTrue();
    }
}
