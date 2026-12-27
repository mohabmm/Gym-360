using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Tests.Domain.Progress;

/// <summary>pt.goal_roadmap: the event the member trains toward and the coach's expected change.</summary>
public sealed class GoalRoadmapTests
{
    private static readonly DateOnly Today = new(2026, 12, 9);
    private static readonly Guid Coach = Guid.NewGuid();

    [Fact]
    public void An_event_in_the_future_keeps_type_date_and_trimmed_label()
    {
        var result = GoalEvent.Create(GoalEventType.Wedding, Today.AddDays(90), "  فرح أختي ", Today);

        result.IsSuccess.Should().BeTrue();
        result.Value.Type.Should().Be(GoalEventType.Wedding);
        result.Value.Date.Should().Be(Today.AddDays(90));
        result.Value.Label.Should().Be("فرح أختي");
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-3)]
    [InlineData(GoalEvent.MaxDaysAhead + 1)]
    public void The_event_date_must_be_after_today_and_within_two_years(int daysAhead)
    {
        GoalEvent.Create(GoalEventType.Summer, Today.AddDays(daysAhead), null, Today)
            .Error.Should().Be(ProgressErrors.InvalidGoalEventDate);
    }

    [Theory]
    [InlineData(1)]
    [InlineData(GoalEvent.MaxDaysAhead)]
    public void Tomorrow_and_exactly_two_years_ahead_are_fine(int daysAhead) =>
        GoalEvent.Create(GoalEventType.Summer, Today.AddDays(daysAhead), new string('x', GoalEvent.MaxLabelLength), Today)
            .IsSuccess.Should().BeTrue();

    [Theory]
    [InlineData(5, 5)]
    [InlineData(0.5, 50)]
    public void An_exact_number_or_the_full_50_kg_can_be_expected(decimal min, decimal max) =>
        ExpectedChange.Create(min, max).IsSuccess.Should().BeTrue();

    [Fact]
    public void A_long_label_or_unknown_type_is_refused()
    {
        GoalEvent.Create(GoalEventType.Other, Today.AddDays(10), new string('x', GoalEvent.MaxLabelLength + 1), Today)
            .Error.Should().Be(ProgressErrors.InvalidGoalEventLabel);
        GoalEvent.Create((GoalEventType)99, Today.AddDays(10), null, Today)
            .Error.Should().Be(ProgressErrors.InvalidGoalEvent);
    }

    [Theory]
    [InlineData(0, 5)]
    [InlineData(6, 5)]
    [InlineData(5, 51)]
    public void The_expected_change_is_a_positive_range_up_to_50_kg(decimal min, decimal max)
    {
        ExpectedChange.Create(min, max).Error.Should().Be(ProgressErrors.InvalidExpectedChange);
    }

    [Fact]
    public void A_goal_keeps_and_clears_the_event_and_the_coach_range()
    {
        var goal = ProgressGoal.Create(Guid.NewGuid(), Guid.NewGuid(), new ProgressGoalChoice(ProgressGoalType.LoseFat, 80m, Coach)).Value;
        var wedding = GoalEvent.Create(GoalEventType.Wedding, Today.AddDays(98), null, Today).Value;

        goal.SetEvent(wedding);
        goal.SetExpectedChange(ExpectedChange.Create(7m, 11m).Value, Coach);

        goal.Event.Should().Be(wedding);
        goal.Expected!.MinKg.Should().Be(7m);
        goal.Expected.MaxKg.Should().Be(11m);
        goal.ExpectedSetBy.Should().Be(Coach);

        goal.SetEvent(null);
        goal.SetExpectedChange(null, Coach);

        goal.Event.Should().BeNull();
        goal.Expected.Should().BeNull();
        goal.ExpectedSetBy.Should().BeNull();
    }
}
