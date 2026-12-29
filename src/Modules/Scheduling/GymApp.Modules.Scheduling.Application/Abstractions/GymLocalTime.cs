using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Modules.Scheduling.Application.Abstractions;

/// <summary>
/// Converts between UTC and gym-local wall-clock time. Sessions store
/// ScheduledDate/ScheduledTime as the gym's local wall-clock, so any comparison
/// against "now" must go through here rather than treating the stored value as UTC.
/// All gyms are in Egypt (MVP), so the zone is fixed to Africa/Cairo.
/// </summary>
internal static class GymLocalTime
{
    private static readonly TimeZoneInfo EgyptTimeZone = ResolveEgyptTimeZone();

    /// <summary>Gym-local wall-clock for the given UTC instant.</summary>
    public static DateTime FromUtc(DateTime utc) =>
        TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), EgyptTimeZone);

    /// <summary>
    /// The gym's calendar date at the given UTC instant. Use this — not the UTC date —
    /// wherever "today" is compared with a session's (gym-local) ScheduledDate: between
    /// midnight and 02:00/03:00 Cairo time the UTC date is still yesterday.
    /// </summary>
    public static DateOnly Today(DateTime utcNow) => DateOnly.FromDateTime(FromUtc(utcNow));

    /// <summary>The gym's day at the given UTC instant, with the moment it began.</summary>
    public static GymDay DayAt(DateTime utcNow)
    {
        var today = Today(utcNow);
        return new GymDay(today, ToUtc(today, TimeOnly.MinValue));
    }

    /// <summary>The gym's calendar date right now.</summary>
    public static DateOnly Today() => Today(DateTime.UtcNow);

    /// <summary>
    /// UTC instant for the given gym-local wall-clock value. The hour that summer time skips
    /// (00:00 to 01:00 on one Friday in April) reads as an hour later instead of throwing.
    /// </summary>
    public static DateTime ToUtc(DateTime gymLocal)
    {
        var local = DateTime.SpecifyKind(gymLocal, DateTimeKind.Unspecified);
        return TimeZoneInfo.ConvertTimeToUtc(EgyptTimeZone.IsInvalidTime(local) ? local.AddHours(1) : local, EgyptTimeZone);
    }

    /// <summary>
    /// The real UTC instant of a session's gym-local date and time. This is what
    /// clients get as <c>scheduledAt</c>, so a phone in any zone can compare it
    /// with its own clock and show it in local time.
    /// </summary>
    public static DateTime ToUtc(DateOnly date, TimeOnly time) => ToUtc(date.ToDateTime(time));

    private static TimeZoneInfo ResolveEgyptTimeZone()
    {
        // .NET 8 accepts both IANA and Windows IDs via the TZ data, but fall back
        // just in case the host OS only ships one family.
        foreach (var id in new[] { "Africa/Cairo", "Egypt Standard Time" })
        {
            try
            {
                return TimeZoneInfo.FindSystemTimeZoneById(id);
            }
            catch (TimeZoneNotFoundException)
            {
            }
        }

        throw new InvalidOperationException("Egypt time zone is not available on this host.");
    }
}
