namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>Gym-local dates. All gyms are in Egypt (MVP), so the zone is fixed to Africa/Cairo.</summary>
internal static class DietCalendar
{
    private static readonly TimeZoneInfo Egypt = Resolve();

    public static DateOnly Today() =>
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, Egypt));

    /// <summary>The gym-local date of a stored UTC time.</summary>
    public static DateOnly DateOf(DateTime utc) =>
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), Egypt));

    /// <summary>The UTC moment the gym-local <paramref name="date"/> starts.</summary>
    public static DateTime StartOf(DateOnly date)
    {
        var midnight = date.ToDateTime(TimeOnly.MinValue);
        // Egypt moves its clock forward at midnight, so that day has no 00:00: it starts at 01:00.
        return TimeZoneInfo.ConvertTimeToUtc(Egypt.IsInvalidTime(midnight) ? midnight.AddHours(1) : midnight, Egypt);
    }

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
