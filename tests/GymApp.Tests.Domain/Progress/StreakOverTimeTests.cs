using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;

namespace GymApp.Tests.Domain.Progress;

/// <summary>Streaks across the new year, and what a member who stopped coming should see.</summary>
public sealed class StreakOverTimeTests
{
    private static Streak Active(StreakType type, params string[] days)
    {
        var streak = Streak.Create(Guid.NewGuid(), Guid.NewGuid(), type).Value;
        foreach (var day in days)
            streak.RecordActivity(DateOnly.Parse(day));
        return streak;
    }

    // 2026 has 53 weeks: the week of 28 December is week 53, the next is week 1 of 2027. Comparing
    // week numbers alone, 1 - 53 was "not the next week" and the streak went back to one.
    [Theory]
    [InlineData("2026-12-22", "2026-12-29", "2027-01-05", 3)]
    [InlineData("2024-12-24", "2024-12-31", "2025-01-07", 3)]
    [InlineData("2026-12-26", "2027-01-01", "2027-01-02", 2)] // Saturday to Friday is one week, the next Saturday a new one
    [InlineData("2026-12-22", "2026-12-29", "2026-12-31", 2)] // twice in one week counts once and loses nothing
    [InlineData("2026-12-22", "2027-01-05", "2027-01-12", 2)] // the week between was missed
    public void Training_every_week_through_the_new_year_keeps_the_streak(string first, string second, string third, int weeks) =>
        Active(StreakType.WeeklyWorkout, first, second, third).CurrentStreak.Should().Be(weeks);

    // The gym's week starts on Saturday, as the member's week card and the plan's week count do.
    [Theory]
    [InlineData("2027-01-01", "2027-01-02", 2)] // Friday, then the Saturday that opens a new week
    [InlineData("2026-12-26", "2026-12-28", 1)] // Saturday and Monday of one week
    [InlineData("2026-12-27", "2026-12-28", 1)] // Sunday and Monday of one week
    [InlineData("2026-12-26", "2027-01-01", 1)] // the first and the last day of one week
    public void A_new_week_starts_on_Saturday(string first, string second, int weeks) =>
        Active(StreakType.WeeklyWorkout, first, second).CurrentStreak.Should().Be(weeks);

    [Fact]
    public void The_same_week_number_a_year_later_is_a_new_start()
    {
        var streak = Active(StreakType.WeeklyWorkout, "2025-03-03", "2025-03-10");

        streak.RecordActivity(new DateOnly(2026, 3, 9));

        streak.CurrentStreak.Should().Be(1);
        streak.LongestStreak.Should().Be(2);
    }

    [Theory]
    [InlineData("2026-12-29", "2027-01-05", 1)] // next week: still alive
    [InlineData("2026-12-29", "2027-01-12", 0)] // a week missed over the new year
    [InlineData("2026-06-01", "2027-01-05", 0)] // seven months away
    public void A_weekly_streak_breaks_after_a_missed_week_even_across_the_year(string last, string today, int expected)
    {
        var streak = Active(StreakType.WeeklyWorkout, last);

        streak.ResetIfBroken(DateOnly.Parse(today));

        streak.CurrentStreak.Should().Be(expected);
    }

    // Trained Monday to Wednesday. On Thursday the streak can still be saved, on Friday it is gone.
    [Theory]
    [InlineData("2026-12-30", 3)]
    [InlineData("2026-12-31", 3)]
    [InlineData("2027-01-01", 0)]
    [InlineData("2027-02-15", 0)]
    public void The_streak_shown_today_is_zero_once_a_day_was_missed(string today, int shown)
    {
        var streak = Active(StreakType.DailyWorkout, "2026-12-28", "2026-12-29", "2026-12-30");

        streak.CurrentOn(DateOnly.Parse(today)).Should().Be(shown);
        streak.LongestStreak.Should().Be(3);
    }

    [Fact]
    public void A_second_visit_in_the_same_week_moves_the_last_activity_day()
    {
        var streak = Active(StreakType.WeeklyWorkout, "2026-12-28", "2026-12-31");

        streak.CurrentStreak.Should().Be(1);
        streak.LastActivityDate.Should().Be(new DateOnly(2026, 12, 31));
    }
}
