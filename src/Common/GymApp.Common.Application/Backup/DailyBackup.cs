using GymApp.Common.Application.Time;

namespace GymApp.Common.Application.Backup;

public enum BackupState
{
    /// <summary>The latest copy that was due exists and was read back.</summary>
    Ok,

    /// <summary>A copy that was due is missing.</summary>
    Late,
}

/// <summary>A copy that was written and read back: when it was started and which of the files holds it.</summary>
public sealed record GoodCopy(DateTime TakenAtUtc, int Slot);

/// <summary>
/// When the database copy is due and which file it goes to: every day at 03:30 in Cairo, into the
/// oldest of eight files. A copy that fails can only ruin the file it was writing, so the last seven
/// good ones stay however long the trouble lasts, and nothing ever has to be deleted.
/// </summary>
public static class DailyBackup
{
    public const int Slots = 8;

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

    public static bool IsDue(GoodCopy? last, DateTime utcNow) =>
        last is null || last.TakenAtUtc < LatestDueUtc(utcNow);

    public static BackupState StateAt(GoodCopy? last, DateTime utcNow) =>
        IsDue(last, utcNow - Grace) ? BackupState.Late : BackupState.Ok;

    /// <summary>The file after the last GOOD copy: every new try after a failure goes to that same file.</summary>
    public static int NextSlot(GoodCopy? last) => last is null ? 1 : last.Slot % Slots + 1;
}
