using GymApp.Common.Domain;
using GymApp.Modules.Progress.Domain.Enums;

namespace GymApp.Modules.Progress.Domain.ValueObjects;

/// <summary>
/// pt.goal_roadmap: the date the member trains toward ("before my sister's wedding on 15 March").
/// The date is in the future and at most two years away; the label is optional free text.
/// </summary>
public sealed record GoalEvent
{
    public const int MaxLabelLength = 40;
    public const int MaxDaysAhead = 730;

    private GoalEvent(GoalEventType type, DateOnly date, string? label)
    {
        Type = type;
        Date = date;
        Label = label;
    }

    public GoalEventType Type { get; }
    public DateOnly Date { get; }
    public string? Label { get; }

    public static Result<GoalEvent> Create(GoalEventType type, DateOnly date, string? label, DateOnly today)
    {
        if (!Enum.IsDefined(type))
            return Result.Failure<GoalEvent>(ProgressErrors.InvalidGoalEvent);

        if (date <= today || date > today.AddDays(MaxDaysAhead))
            return Result.Failure<GoalEvent>(ProgressErrors.InvalidGoalEventDate);

        var trimmed = string.IsNullOrWhiteSpace(label) ? null : label.Trim();
        if (trimmed is { Length: > MaxLabelLength })
            return Result.Failure<GoalEvent>(ProgressErrors.InvalidGoalEventLabel);

        return Result.Success(new GoalEvent(type, date, trimmed));
    }

    /// <summary>Rebuilds a stored event without re-checking the date (it may be in the past now).</summary>
    public static GoalEvent Restore(GoalEventType type, DateOnly date, string? label) => new(type, date, label);
}

/// <summary>pt.goal_roadmap: the coach's expected change in kg by the event date (always positive).</summary>
public sealed record ExpectedChange
{
    public const decimal Limit = 50m;

    private ExpectedChange(decimal minKg, decimal maxKg)
    {
        MinKg = minKg;
        MaxKg = maxKg;
    }

    public decimal MinKg { get; }
    public decimal MaxKg { get; }

    public static Result<ExpectedChange> Create(decimal minKg, decimal maxKg)
    {
        var change = new ExpectedChange(minKg, maxKg);
        return change.IsValid
            ? Result.Success(change)
            : Result.Failure<ExpectedChange>(ProgressErrors.InvalidExpectedChange);
    }

    /// <summary>0 &lt; min ≤ max ≤ <see cref="Limit"/>.</summary>
    private bool IsValid => MinKg > 0 && MinKg <= MaxKg && MaxKg <= Limit;

    public static ExpectedChange Restore(decimal minKg, decimal maxKg) => new(minKg, maxKg);
}
