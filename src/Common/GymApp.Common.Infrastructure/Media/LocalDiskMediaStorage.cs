using GymApp.Common.Application.Media;
using GymApp.Common.Domain;
using Microsoft.Extensions.Configuration;

namespace GymApp.Common.Infrastructure.Media;

/// <summary>
/// Images on a mounted volume (<c>Media:StorageRoot</c>, e.g. the Dokploy volume at /app/media).
/// Keys are generated here and checked against <see cref="MediaRules.IsValidKey"/> before any
/// file access, so a key can never point outside the root. Images are kept without what the camera
/// wrote beside the picture (see <see cref="ImageMetadata"/>).
/// </summary>
public sealed class LocalDiskMediaStorage : IMediaStorage
{
    private readonly string _root;

    public LocalDiskMediaStorage(IConfiguration configuration)
    {
        _root = Path.GetFullPath(configuration["Media:StorageRoot"]
            ?? Path.Combine(Path.GetTempPath(), "gymapp-media"));
        Directory.CreateDirectory(_root);
    }

    public async Task<Result<StoredMedia>> SaveAsync(MediaUpload upload, CancellationToken cancellationToken = default)
    {
        if (!MediaRules.IsValidCategory(upload.Category))
            return Result.Failure<StoredMedia>(MediaRules.InvalidCategory);

        var buffer = await ReadBoundedAsync(upload.Content, cancellationToken);
        if (buffer.IsFailure)
            return Result.Failure<StoredMedia>(buffer.Error);

        var bytes = buffer.Value;
        var contentType = MediaRules.DetectImageType(bytes.AsSpan(0, Math.Min(bytes.Length, 16)));
        if (contentType is null)
            return Result.Failure<StoredMedia>(MediaRules.UnsupportedType);

        bytes = ImageMetadata.Remove(bytes, contentType);
        var key = MediaRules.NewKey(upload.GymId, upload.Category, contentType);
        var path = PathOf(key);
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        await File.WriteAllBytesAsync(path, bytes, cancellationToken);
        return Result.Success(new StoredMedia(key, contentType, bytes.Length));
    }

    public async Task<MediaFile?> OpenAsync(string key, CancellationToken cancellationToken = default)
    {
        if (!MediaRules.IsValidKey(key) || !File.Exists(PathOf(key)))
            return null;

        // Cleaned again on the way out, for the files stored before SaveAsync did it.
        var contentType = MediaRules.ContentTypeOf(key);
        var bytes = await File.ReadAllBytesAsync(PathOf(key), cancellationToken);
        return new MediaFile(new MemoryStream(ImageMetadata.Remove(bytes, contentType)), contentType);
    }

    public Task DeleteAsync(string key, CancellationToken cancellationToken = default)
    {
        if (MediaRules.IsValidKey(key) && File.Exists(PathOf(key)))
            File.Delete(PathOf(key));
        return Task.CompletedTask;
    }

    private string PathOf(string key) => Path.Combine(_root, key.Replace('/', Path.DirectorySeparatorChar));

    private static async Task<Result<byte[]>> ReadBoundedAsync(Stream content, CancellationToken cancellationToken)
    {
        using var memory = new MemoryStream();
        var chunk = new byte[81920];
        int read;
        while ((read = await content.ReadAsync(chunk, cancellationToken)) > 0)
        {
            if (memory.Length + read > MediaRules.MaxBytes)
                return Result.Failure<byte[]>(MediaRules.TooLarge);
            memory.Write(chunk, 0, read);
        }

        return memory.Length == 0 ? Result.Failure<byte[]>(MediaRules.Empty) : Result.Success(memory.ToArray());
    }
}
