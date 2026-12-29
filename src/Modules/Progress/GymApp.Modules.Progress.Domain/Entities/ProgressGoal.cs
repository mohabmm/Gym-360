using GymApp.Common.Domain;
using GymApp.Modules.Progress.Domain.DomainEvents;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Domain.Entities;

/// <summary>
/// pt.progress_measurements: the member's goal at one gym (one row per member and gym).
/// Set by the coach on the first measurement or by the member; the apps color changes by it.
/// </summary>
public sealed class ProgressGoal : Entity
{
    private const decimal MaxTargetWeight = 500m;

    private ProgressGoal() { }

    private ProgressGoal(Guid id, Guid userId, Guid gymId) : base(id)
    {
        UserId = userId;
        GymId = gymId;
    }

    public Guid UserId { get; private set; }
    public Guid GymId { get; private set; }
    public ProgressGoalType Goal { get; private set; }
    public decimal? TargetWeight { get; private set; }
    public Guid SetBy { get; private set; }
    public DateTime UpdatedAt { get; private set; }

    /// <summary>pt.goal_roadmap: what the member trains toward and when; null until they pick one.</summary>
    public GoalEventType? EventType { get; private set; }
    public DateOnly? EventDate { get; private set; }
    public string? EventLabel { get; private set; }

    /// <summary>pt.goal_roadmap: the coach's expected change in kg by the event date; null = not set.</summary>
    public decimal? ExpectedMinKg { get; private set; }
    public decimal? ExpectedMaxKg { get; private set; }
    public Guid? ExpectedSetBy { get; private set; }

    /// <summary>What the coach was answering: this goal, by this date, on this day. The member may
    /// change their goal or date later; the coach's words stay about the old one.</summary>
    public ProgressGoalType? ExpectedForGoal { get; private set; }
    public DateOnly? ExpectedForDate { get; private set; }
    public DateTime? ExpectedSetAt { get; private set; }

    public GoalEvent? Event => EventType is { } type && EventDate is { } date
        ? GoalEvent.Restore(type, date, EventLabel)
        : null;

    public ExpectedChange? Expected => ExpectedMinKg is { } min && ExpectedMaxKg is { } max
        ? ExpectedChange.Restore(min, max)
        : null;

    public static Result<ProgressGoal> Create(Guid userId, Guid gymId, ProgressGoalChoice choice)
    {
        var goal = new ProgressGoal(Guid.NewGuid(), userId, gymId);
        var applied = goal.Change(choice);
        return applied.IsSuccess ? Result.Success(goal) : Result.Failure<ProgressGoal>(applied.Error);
    }

    public Result Change(ProgressGoalChoice choice)
    {
        if (choice.TargetWeight is <= 0 or > MaxTargetWeight)
            return Result.Failure(ProgressErrors.InvalidTargetWeight);

        Goal = choice.Goal;
        TargetWeight = choice.TargetWeight;
        SetBy = choice.SetBy;
        UpdatedAt = DateTime.UtcNow;
        return Result.Success();
    }

    /// <summary>The member set or changed it themselves; their coach hears of it.</summary>
    public void MemberChangedIt() => RaiseDomainEvent(new MemberChangedGoalDomainEvent(UserId, GymId));

    /// <summary>Sets or clears (null) the event the member trains toward.</summary>
    public void SetEvent(GoalEvent? goalEvent)
    {
        EventType = goalEvent?.Type;
        EventDate = goalEvent?.Date;
        EventLabel = goalEvent?.Label;
        UpdatedAt = DateTime.UtcNow;
    }

    /// <summary>The coach sets or clears (null) the expected change by the event date.</summary>
    public void SetExpectedChange(ExpectedChange? expected, Guid coachId)
    {
        if (expected is null)
            ForgetExpectedChange();
        else if (expected != Expected || !IsExpectedForTheGoalOfNow)
            Expect(expected, coachId);
    }

    private bool IsExpectedForTheGoalOfNow => ExpectedForGoal == Goal && ExpectedForDate == EventDate;

    private void Expect(ExpectedChange expected, Guid coachId)
    {
        ExpectedForGoal = Goal;
        ExpectedForDate = EventDate;
        ExpectedSetAt = UpdatedAt = DateTime.UtcNow;
        ExpectedMinKg = expected.MinKg;
        ExpectedMaxKg = expected.MaxKg;
        ExpectedSetBy = coachId;
    }

    private void ForgetExpectedChange()
    {
        ExpectedForGoal = null;
        ExpectedForDate = null;
        ExpectedSetAt = null;
        ExpectedMinKg = null;
        ExpectedMaxKg = null;
        ExpectedSetBy = null;
        UpdatedAt = DateTime.UtcNow;
    }
}

/// <summary>A goal, optional target weight (kg) and who chose it.</summary>
public sealed record ProgressGoalChoice(ProgressGoalType Goal, decimal? TargetWeight, Guid SetBy);
