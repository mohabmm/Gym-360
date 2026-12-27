using GymApp.Common.Domain;
using GymApp.Modules.Progress.Domain.DomainEvents;
using GymApp.Modules.Progress.Domain.Enums;

namespace GymApp.Modules.Progress.Domain.Entities;

public sealed class Streak : Entity
{
    private static readonly int[] Milestones = { 7, 30, 60, 90, 180, 365 };

    private Streak() { }

    private Streak(
        Guid id,
        Guid userId,
        Guid gymId,
        StreakType streakType)
        : base(id)
    {
        UserId = userId;
        GymId = gymId;
        StreakType = streakType;
        CurrentStreak = 0;
        LongestStreak = 0;
        LastActivityDate = DateOnly.MinValue;
        UpdatedAt = DateTime.UtcNow;
    }

    public Guid UserId { get; private set; }
    public Guid GymId { get; private set; }
    public int CurrentStreak { get; private set; }
    public int LongestStreak { get; private set; }
    public StreakType StreakType { get; private set; }
    public DateOnly LastActivityDate { get; private set; }
    public DateTime UpdatedAt { get; private set; }

    public static Result<Streak> Create(
        Guid userId,
        Guid gymId,
        StreakType streakType)
    {
        var streak = new Streak(
            Guid.NewGuid(),
            userId,
            gymId,
            streakType);

        return Result.Success(streak);
    }

    public void RecordActivity(DateOnly date)
    {
        if (date <= LastActivityDate)
        {
            return;
        }

        bool isFirstActivity = LastActivityDate == DateOnly.MinValue;

        // For weekly streaks, only increment when moving to a new week
        if (!isFirstActivity && IsRepeatWithinSameWeek(date))
        {
            TouchLastActivity(date);
            return;
        }

        CurrentStreak = isFirstActivity || IsContinuation(date) ? CurrentStreak + 1 : 1;
        TouchLastActivity(date);

        if (CurrentStreak > LongestStreak)
        {
            LongestStreak = CurrentStreak;
        }

        RaiseMilestoneIfReached();
    }

    /// <summary>The streak to show on <paramref name="today"/>: zero once a day (or week) was missed.</summary>
    public int CurrentOn(DateOnly today) => IsBrokenBy(today) ? 0 : CurrentStreak;

    public void ResetIfBroken(DateOnly today)
    {
        if (IsBrokenBy(today))
        {
            CurrentStreak = 0;
            UpdatedAt = DateTime.UtcNow;
        }
    }

    private bool IsBrokenBy(DateOnly today) =>
        LastActivityDate != DateOnly.MinValue && StepsSinceLastActivity(today) > 1;

    private bool IsContinuation(DateOnly date) => StepsSinceLastActivity(date) == 1;

    private bool IsRepeatWithinSameWeek(DateOnly date) =>
        StreakType == StreakType.WeeklyWorkout && StepsSinceLastActivity(date) == 0;

    // Days for a daily streak, weeks for a weekly one.
    private int StepsSinceLastActivity(DateOnly date) => StreakType == StreakType.WeeklyWorkout
        ? WeekIndex(date) - WeekIndex(LastActivityDate)
        : date.DayNumber - LastActivityDate.DayNumber;

    private void TouchLastActivity(DateOnly date)
    {
        LastActivityDate = date;
        UpdatedAt = DateTime.UtcNow;
    }

    private void RaiseMilestoneIfReached()
    {
        if (!Milestones.Contains(CurrentStreak))
        {
            return;
        }

        RaiseDomainEvent(new StreakMilestoneReachedDomainEvent(
            UserId,
            GymId,
            StreakType.ToString(),
            CurrentStreak));
    }

    // The gym's week runs Saturday to Friday (day 0, 0001-01-01, was a Monday, hence the 2). Weeks are
    // counted from year 1, not by their number in the year: that starts again at 1, which broke every
    // weekly streak at the new year.
    private static int WeekIndex(DateOnly date) => (date.DayNumber + 2) / 7;
}
