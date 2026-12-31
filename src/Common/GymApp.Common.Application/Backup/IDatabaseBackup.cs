namespace GymApp.Common.Application.Backup;

/// <summary>Copies of the whole database, kept next to it on the server.</summary>
public interface IDatabaseBackup
{
    /// <summary>The last copy that was written AND read back; null = never.</summary>
    Task<GoodCopy?> LastGoodCopyAsync(CancellationToken cancellationToken);

    /// <summary>Writes the copy over the file of its slot and reads it back. Throws when either fails.</summary>
    Task TakeAsync(GoodCopy copy, CancellationToken cancellationToken);

    /// <summary>
    /// A copy with a name of its own, taken before a change that cannot be undone and read back.
    /// It is not one of the daily files, so no later copy is written over it. Throws when it fails.
    /// </summary>
    Task KeepAsync(string name, CancellationToken cancellationToken);
}
