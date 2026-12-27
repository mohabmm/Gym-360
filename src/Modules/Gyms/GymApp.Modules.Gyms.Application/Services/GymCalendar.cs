namespace GymApp.Modules.Gyms.Application.Services;

/// <summary>
/// Gym-local calendar days. All gyms are in Egypt (MVP), so the zone is fixed to Africa/Cairo.
/// "Today" for check-ins must come from here, not from the UTC date: between midnight and
/// 02:00 (winter) / 03:00 (summer) Cairo time the UTC date is still yesterday.
/// </summary>
internal static class GymCalendar
{
    private static readonly TimeZoneInfo Egypt = Resolve();

    /// <summary>The gym's calendar date at the given UTC instant.</summary>
    public static DateOnly LocalDate(DateTime utc) =>
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), Egypt));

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
            StartOfDayUtc(new DateOnly(today.Year, today.Month, 1)));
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

internal sealed record CheckInWindows(DateTime TodayStartUtc, DateTime WeekStartUtc, DateTime MonthStartUtc);
