namespace GymApp.Modules.Progress.Domain.ValueObjects;

/// <summary>
/// The apps send the member's local date, and Egypt is UTC+2/+3, so "today" on the phone can be
/// tomorrow in UTC. Saving and reading use the same latest day so a just-saved entry is always shown.
/// </summary>
public static class ProgressDates
{
    /// <summary>The latest day an entry may have: UTC today plus one day of slack.</summary>
    public static DateOnly LatestRecordable() => DateOnly.FromDateTime(DateTime.UtcNow).AddDays(1);

    /// <summary>Every entry up to <see cref="LatestRecordable"/>.</summary>
    public static DateRange AllTime() => new(DateOnly.MinValue, LatestRecordable());
}
