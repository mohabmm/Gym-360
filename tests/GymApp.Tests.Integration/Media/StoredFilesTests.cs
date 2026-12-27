using GymApp.Common.Application.Media;
using GymApp.Common.Infrastructure.Media;
using Microsoft.Extensions.Configuration;

namespace GymApp.Tests.Integration.Media;

/// <summary>Members' pictures on the server's disk: deleting one removes that file, and nothing outside the folder.</summary>
public sealed class StoredFilesTests : IDisposable
{
    private readonly string _root = Path.Combine(Path.GetTempPath(), $"stored-files-{Guid.NewGuid():N}");
    private readonly LocalDiskMediaStorage _storage;

    public StoredFilesTests() => _storage = new LocalDiskMediaStorage(new ConfigurationBuilder()
        .AddInMemoryCollection(new Dictionary<string, string?> { ["Media:StorageRoot"] = Path.Combine(_root, "media") })
        .Build());

    public void Dispose() => Directory.Delete(_root, recursive: true);

    private async Task<string> StoreAsync()
    {
        using var png = new MemoryStream(Convert.FromBase64String(
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="));
        return (await _storage.SaveAsync(new MediaUpload(Guid.NewGuid(), "progress-photos", png))).Value.Key;
    }

    [Fact]
    public async Task A_deleted_picture_is_gone_and_the_others_stay()
    {
        var (deleted, kept) = (await StoreAsync(), await StoreAsync());

        await _storage.DeleteAsync(deleted);
        await _storage.DeleteAsync(deleted);

        (await _storage.OpenAsync(deleted)).Should().BeNull();
        (await _storage.OpenAsync(kept)).Should().NotBeNull();
    }

    [Fact]
    public async Task A_key_that_points_outside_the_folder_deletes_and_opens_nothing()
    {
        var outside = Path.Combine(_root, "secret.png");
        await File.WriteAllTextAsync(outside, "x");

        await _storage.DeleteAsync("../secret.png");

        File.Exists(outside).Should().BeTrue();
        (await _storage.OpenAsync("../secret.png")).Should().BeNull();
    }
}
