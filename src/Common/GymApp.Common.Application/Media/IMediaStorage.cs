using GymApp.Common.Domain;

namespace GymApp.Common.Application.Media;

/// <summary>
/// Stores uploaded images (progress photos, success stories). Bytes only: who may read a file is
/// decided by the module endpoint that serves it, never by a public URL.
/// </summary>
public interface IMediaStorage
{
    /// <summary>Validates (type by content, size) and saves; returns the storage key.</summary>
    Task<Result<StoredMedia>> SaveAsync(MediaUpload upload, CancellationToken cancellationToken = default);

    /// <summary>The file, or null when the key is unknown or malformed.</summary>
    Task<MediaFile?> OpenAsync(string key, CancellationToken cancellationToken = default);

    /// <summary>Deletes the file if it exists (account deletion, withdrawn stories).</summary>
    Task DeleteAsync(string key, CancellationToken cancellationToken = default);
}

/// <summary>An upload for one gym. Category is a short lower-case folder name, e.g. "progress-photos".</summary>
public sealed record MediaUpload(Guid GymId, string Category, Stream Content);

public sealed record StoredMedia(string Key, string ContentType, long Length);

public sealed record MediaFile(Stream Content, string ContentType);
