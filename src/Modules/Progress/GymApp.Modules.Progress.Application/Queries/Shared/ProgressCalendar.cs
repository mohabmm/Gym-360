namespace GymApp.Modules.Progress.Application.Queries.Shared;

/// <summary>Gym-local dates. All gyms are in Egypt (MVP), so the zone is fixed to Africa/Cairo.</summary>
internal static class ProgressCalendar
{
    private static readonly TimeZoneInfo Egypt = Resolve();

    /// <summary>The gym's calendar date at a UTC instant: after midnight in Cairo it is already the next day.</summary>
    public static DateOnly DateOf(DateTime utc) =>
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), Egypt));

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
