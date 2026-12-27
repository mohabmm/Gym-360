namespace GymApp.Common.Application.Backup;

/// <summary>Copies of the whole database, kept next to it on the server.</summary>
public interface IDatabaseBackup
{
    /// <summary>When the last copy that was written AND read back was started; null = never.</summary>
    Task<DateTime?> LastGoodCopyUtcAsync(CancellationToken cancellationToken);

    /// <summary>Writes a copy to <paramref name="fileName"/>, replacing that file, and reads it back. Throws when either fails.</summary>
    Task TakeAsync(string fileName, DateTime startedAtUtc, CancellationToken cancellationToken);
}
