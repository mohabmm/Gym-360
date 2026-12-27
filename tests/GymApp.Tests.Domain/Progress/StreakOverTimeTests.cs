using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;

namespace GymApp.Tests.Domain.Progress;

/// <summary>Streaks across the new year, and what a member who stopped coming should see.</summary>
public sealed class StreakOverTimeTests
{
    private static Streak Active(StreakType type, params DateOnly[] days)
    {
        var streak = Streak.Create(Guid.NewGuid(), Guid.NewGuid(), type).Value;
        foreach (var day in days)
            streak.RecordActivity(day);
        return streak;
    }

    private static DateOnly On(string day) => DateOnly.Parse(day);

    private static int WeeksInARow(params DateOnly[] visits) => Active(StreakType.WeeklyWorkout, visits).CurrentStreak;

    // 2026 has 53 weeks: the week of 28 December is week 53, the next is week 1 of 2027. Comparing
    // week numbers alone, 1 - 53 was "not the next week" and the streak went back to one.
    [Fact]
    public void Training_every_week_through_the_new_year_keeps_the_streak()
    {
        WeeksInARow(On("2026-12-22"), On("2026-12-29"), On("2027-01-05")).Should().Be(3);
        WeeksInARow(On("2024-12-24"), On("2024-12-31"), On("2025-01-07")).Should().Be(3);
        WeeksInARow(On("2026-12-26"), On("2027-01-01"), On("2027-01-02")).Should().Be(2, "Saturday to Friday is one week, the next Saturday a new one");
    }

    [Fact]
    public void Twice_in_one_week_counts_once_and_a_missed_week_starts_again()
    {
        WeeksInARow(On("2026-12-22"), On("2026-12-29"), On("2026-12-31")).Should().Be(2);
        WeeksInARow(On("2026-12-22"), On("2027-01-05"), On("2027-01-12")).Should().Be(2, "the week between was missed");
    }

    // The gym's week starts on Saturday, as the member's week card and the plan's week count do.
    [Fact]
    public void A_new_week_starts_on_Saturday()
    {
        WeeksInARow(On("2027-01-01"), On("2027-01-02")).Should().Be(2, "Friday closes a week and Saturday opens the next");
        WeeksInARow(On("2026-12-26"), On("2026-12-28")).Should().Be(1, "Saturday and Monday are in one week");
        WeeksInARow(On("2026-12-27"), On("2026-12-28")).Should().Be(1, "Sunday and Monday are in one week");
        WeeksInARow(On("2026-12-26"), On("2027-01-01")).Should().Be(1, "Saturday and Friday are the first and last day of one week");
    }

    [Fact]
    public void The_same_week_number_a_year_later_is_a_new_start()
    {
        var streak = Active(StreakType.WeeklyWorkout, On("2025-03-03"), On("2025-03-10"));

        streak.RecordActivity(On("2026-03-09"));

        streak.CurrentStreak.Should().Be(1);
        streak.LongestStreak.Should().Be(2);
    }

    private static int WeeksLeft(DateOnly lastVisit, DateOnly today)
    {
        var streak = Active(StreakType.WeeklyWorkout, lastVisit);
        streak.ResetIfBroken(today);
        return streak.CurrentStreak;
    }

    [Fact]
    public void A_weekly_streak_breaks_after_a_missed_week_even_across_the_year()
    {
        WeeksLeft(On("2026-12-29"), today: On("2027-01-05")).Should().Be(1, "it is the next week: still alive");
        WeeksLeft(On("2026-12-29"), today: On("2027-01-12")).Should().Be(0, "a week was missed over the new year");
        WeeksLeft(On("2026-06-01"), today: On("2027-01-05")).Should().Be(0, "seven months away");
    }

    // Trained Monday to Wednesday. On Thursday the streak can still be saved, on Friday it is gone.
    [Fact]
    public void The_streak_shown_today_is_zero_once_a_day_was_missed()
    {
        var streak = Active(StreakType.DailyWorkout, On("2026-12-28"), On("2026-12-29"), On("2026-12-30"));

        streak.CurrentOn(On("2026-12-30")).Should().Be(3);
        streak.CurrentOn(On("2026-12-31")).Should().Be(3);
        streak.CurrentOn(On("2027-01-01")).Should().Be(0);
        streak.CurrentOn(On("2027-02-15")).Should().Be(0);
        streak.LongestStreak.Should().Be(3);
    }

    [Fact]
    public void A_second_visit_in_the_same_week_moves_the_last_activity_day()
    {
        var streak = Active(StreakType.WeeklyWorkout, On("2026-12-28"), On("2026-12-31"));

        streak.CurrentStreak.Should().Be(1);
        streak.LastActivityDate.Should().Be(new DateOnly(2026, 12, 31));
    }
}
