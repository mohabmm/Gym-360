namespace GymApp.Common.Application.Backup;

/// <summary>Copies of the whole database, kept next to it on the server.</summary>
public interface IDatabaseBackup
{
    /// <summary>The last copy that was written AND read back; null = never.</summary>
    Task<GoodCopy?> LastGoodCopyAsync(CancellationToken cancellationToken);

    /// <summary>Writes the copy over the file of its slot and reads it back. Throws when either fails.</summary>
    Task TakeAsync(GoodCopy copy, CancellationToken cancellationToken);
}
