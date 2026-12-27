using GymApp.Common.Application.Time;

namespace GymApp.Common.Application.Backup;

public enum BackupState
{
    /// <summary>The latest copy that was due exists and was read back.</summary>
    Ok,

    /// <summary>A copy that was due is missing.</summary>
    Late,
}

/// <summary>
/// When the database copy is due and which file it goes to: every day at 03:30 in Cairo, one file
/// per weekday, so a week is kept and nothing ever has to be deleted.
/// </summary>
public static class DailyBackup
{
    private static readonly TimeOnly DueAt = new(3, 30);

    /// <summary>How long a copy may take, tries included, before it counts as missing.</summary>
    private static readonly TimeSpan Grace = TimeSpan.FromHours(2);

    /// <summary>The last 03:30 (Cairo) that has passed.</summary>
    public static DateTime LatestDueUtc(DateTime utcNow)
    {
        var today = GymCalendar.LocalDate(utcNow);
        var dueToday = GymCalendar.AtUtc(today, DueAt);
        return dueToday <= utcNow ? dueToday : GymCalendar.AtUtc(today.AddDays(-1), DueAt);
    }

    public static bool IsDue(DateTime? lastGoodCopyUtc, DateTime utcNow) =>
        lastGoodCopyUtc is null || lastGoodCopyUtc < LatestDueUtc(utcNow);

    public static BackupState StateAt(DateTime? lastGoodCopyUtc, DateTime utcNow) =>
        IsDue(lastGoodCopyUtc, utcNow - Grace) ? BackupState.Late : BackupState.Ok;

    public static string FileName(DateTime utcNow) =>
        $"daily-{GymCalendar.LocalDate(utcNow).DayOfWeek.ToString().ToLowerInvariant()}.bak";
}
