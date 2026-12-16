using GymApp.Common.Domain;

namespace GymApp.Common.Application.Media;

/// <summary>
/// Stores short voice recordings (a coach's session report). Bytes only: who may hear a file is
/// decided by the module endpoint that serves it, never by a public URL.
/// </summary>
public interface IAudioStorage
{
    /// <summary>Validates (type by content, size) and saves; returns the storage key.</summary>
    Task<Result<StoredMedia>> SaveAsync(MediaUpload upload, CancellationToken cancellationToken = default);

    /// <summary>The file, or null when the key is unknown or malformed.</summary>
    Task<MediaFile?> OpenAsync(string key, CancellationToken cancellationToken = default);

    /// <summary>Deletes the file if it exists (replaced recording, account deletion).</summary>
    Task DeleteAsync(string key, CancellationToken cancellationToken = default);
}
