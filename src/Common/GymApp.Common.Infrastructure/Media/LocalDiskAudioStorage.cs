using GymApp.Common.Application.Media;
using GymApp.Common.Domain;
using Microsoft.Extensions.Configuration;

namespace GymApp.Common.Infrastructure.Media;

/// <summary>
/// Voice recordings on the same mounted volume as images (<c>Media:StorageRoot</c>).
/// Keys are generated here and checked against <see cref="AudioRules.IsValidKey"/> before any
/// file access, so a key can never point outside the root.
/// </summary>
public sealed class LocalDiskAudioStorage : IAudioStorage
{
    private readonly string _root;

    public LocalDiskAudioStorage(IConfiguration configuration)
    {
        _root = Path.GetFullPath(configuration["Media:StorageRoot"]
            ?? Path.Combine(Path.GetTempPath(), "gymapp-media"));
        Directory.CreateDirectory(_root);
    }

    public async Task<Result<StoredMedia>> SaveAsync(MediaUpload upload, CancellationToken cancellationToken = default)
    {
        if (!AudioRules.IsValidCategory(upload.Category))
            return Result.Failure<StoredMedia>(AudioRules.InvalidCategory);

        var buffer = await ReadBoundedAsync(upload.Content, cancellationToken);
        if (buffer.IsFailure)
            return Result.Failure<StoredMedia>(buffer.Error);

        var bytes = buffer.Value;
        var contentType = AudioRules.DetectAudioType(bytes.AsSpan(0, Math.Min(bytes.Length, 16)));
        if (contentType is null)
            return Result.Failure<StoredMedia>(AudioRules.UnsupportedType);

        var key = AudioRules.NewKey(upload.GymId, upload.Category, contentType);
        var path = PathOf(key);
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        await File.WriteAllBytesAsync(path, bytes, cancellationToken);
        return Result.Success(new StoredMedia(key, contentType, bytes.Length));
    }

    public Task<MediaFile?> OpenAsync(string key, CancellationToken cancellationToken = default)
    {
        if (!AudioRules.IsValidKey(key) || !File.Exists(PathOf(key)))
            return Task.FromResult<MediaFile?>(null);

        Stream stream = File.OpenRead(PathOf(key));
        return Task.FromResult<MediaFile?>(new MediaFile(stream, AudioRules.ContentTypeOf(key)));
    }

    public Task DeleteAsync(string key, CancellationToken cancellationToken = default)
    {
        if (AudioRules.IsValidKey(key) && File.Exists(PathOf(key)))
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
            if (memory.Length + read > AudioRules.MaxBytes)
                return Result.Failure<byte[]>(AudioRules.TooLarge);
            memory.Write(chunk, 0, read);
        }

        return memory.Length == 0 ? Result.Failure<byte[]>(AudioRules.Empty) : Result.Success(memory.ToArray());
    }
}
