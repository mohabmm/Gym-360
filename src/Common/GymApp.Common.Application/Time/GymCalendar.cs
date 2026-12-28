namespace GymApp.Common.Application.Time;

/// <summary>
/// Gym-local calendar days. All gyms are in Egypt (MVP), so the zone is fixed to Africa/Cairo.
/// "Today", "December" and the like (check-ins, money, growth charts) must come from here, not
/// from the UTC date: between midnight and 02:00 (winter) / 03:00 (summer) Cairo time the UTC
/// date is still yesterday.
/// </summary>
public static class GymCalendar
{
    private static readonly TimeZoneInfo Egypt = Resolve();

    /// <summary>The gym's calendar date at the given UTC instant.</summary>
    public static DateOnly LocalDate(DateTime utc) =>
        DateOnly.FromDateTime(LocalTime(utc));

    /// <summary>What the clock on the gym's wall shows at the given UTC instant.</summary>
    public static DateTime LocalTime(DateTime utc) =>
        TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), Egypt);

    /// <summary>True when both UTC instants fall on the same gym-local calendar day.</summary>
    public static bool IsSameLocalDay(DateTime utcA, DateTime utcB) => LocalDate(utcA) == LocalDate(utcB);

    /// <summary>The UTC instant at which the given gym-local day starts.</summary>
    public static DateTime StartOfDayUtc(DateOnly day)
    {
        var midnight = day.ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified);

        // Egypt's summer time starts at midnight: that night 00:00 does not exist and the
        // day starts at 01:00.
        if (Egypt.IsInvalidTime(midnight))
            midnight = midnight.AddHours(1);

        return TimeZoneInfo.ConvertTimeToUtc(midnight, Egypt);
    }

    /// <summary>The UTC instant of a wall-clock time on a gym-local day (a time that exists on every day, so not 00:00).</summary>
    public static DateTime AtUtc(DateOnly day, TimeOnly time) =>
        TimeZoneInfo.ConvertTimeToUtc(day.ToDateTime(time, DateTimeKind.Unspecified), Egypt);

    /// <summary>
    /// The last UTC instant of the given gym-local day, for a period that includes that day.
    /// </summary>
    public static DateTime EndOfDayUtc(DateOnly day) =>
        day == DateOnly.MaxValue ? DateTime.MaxValue : StartOfDayUtc(day.AddDays(1)).AddTicks(-1);

    /// <summary>The UTC instant at which the gym's current month starts.</summary>
    public static DateTime StartOfMonthUtc(DateTime utcNow) => StartOfDayUtc(FirstOfMonth(utcNow));

    /// <summary>
    /// Where the gym's current day, week (from Saturday) and month start, as UTC instants to
    /// compare with stored check-in times.
    /// </summary>
    public static CheckInWindows CheckInWindowsAt(DateTime utcNow)
    {
        var today = LocalDate(utcNow);
        return new CheckInWindows(
            StartOfDayUtc(today),
            StartOfDayUtc(today.AddDays(-DaysSinceSaturday(today))),
            StartOfMonthUtc(utcNow));
    }

    /// <summary>The last <paramref name="count"/> gym months, oldest first; the last one is the current month.</summary>
    public static IReadOnlyList<GymMonth> LastMonths(int count, DateTime utcNow)
    {
        var current = FirstOfMonth(utcNow);
        return Enumerable.Range(1 - count, count)
            .Select(offset => current.AddMonths(offset))
            .Select(first => new GymMonth(first, StartOfDayUtc(first), StartOfDayUtc(first.AddMonths(1))))
            .ToList();
    }

    private static DateOnly FirstOfMonth(DateTime utcNow)
    {
        var today = LocalDate(utcNow);
        return new DateOnly(today.Year, today.Month, 1);
    }

    // DayOfWeek counts from Sunday; a gym week in Egypt opens the day before it.
    private static int DaysSinceSaturday(DateOnly day) => ((int)day.DayOfWeek + 1) % 7;

    private static TimeZoneInfo Resolve()
    {
        foreach (var id in new[] { "Africa/Cairo", "Egypt Standard Time" })
        {
            if (TimeZoneInfo.TryFindSystemTimeZoneById(id, out var zone))
                return zone;
        }

        throw new InvalidOperationException("Egypt time zone is not available on this host.");
    }
}

public sealed record CheckInWindows(DateTime TodayStartUtc, DateTime WeekStartUtc, DateTime MonthStartUtc);

/// <summary>One gym-local month: its first day and the UTC instants it runs between (the end is not in it).</summary>
public sealed record GymMonth(DateOnly FirstDay, DateTime StartUtc, DateTime EndUtc)
{
    public bool Contains(DateTime utc) => utc >= StartUtc && utc < EndUtc;
}
