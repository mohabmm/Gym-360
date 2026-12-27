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
        if (!DailyBackup.IsDue(await backup.LastGoodCopyUtcAsync(cancellationToken), now))
            return false;

        await backup.TakeAsync(DailyBackup.FileName(now), now, cancellationToken);
        return true;
    }

    public async Task<BackupState> StateAsync(CancellationToken cancellationToken) =>
        DailyBackup.StateAt(await backup.LastGoodCopyUtcAsync(cancellationToken), clock.UtcNow);
}
