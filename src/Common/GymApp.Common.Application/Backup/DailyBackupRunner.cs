using GymApp.Common.Application.Abstractions;

namespace GymApp.Common.Application.Backup;

/// <summary>
/// Takes the day's copy once. Asked often on purpose: a copy that failed, or that was missed while
/// the server was off or being updated, is taken on the next call.
/// </summary>
public sealed class DailyBackupRunner(IDatabaseBackup backup, IDateTimeProvider clock)
{
    /// <summary>True when a copy was taken now.</summary>
    public async Task<bool> RunIfDueAsync(CancellationToken cancellationToken)
    {
        var now = clock.UtcNow;
        var last = await backup.LastGoodCopyAsync(cancellationToken);
        if (!DailyBackup.IsDue(last, now))
            return false;

        await backup.TakeAsync(new GoodCopy(now, DailyBackup.NextSlot(last)), cancellationToken);
        return true;
    }

    public async Task<BackupStatus> StatusAsync(CancellationToken cancellationToken)
    {
        var last = await backup.LastGoodCopyAsync(cancellationToken);
        return new BackupStatus(DailyBackup.StateAt(last, clock.UtcNow), last?.TakenAtUtc);
    }
}

public sealed record BackupStatus(BackupState State, DateTime? LastGoodCopyAtUtc);
