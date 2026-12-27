using System.Text;
using FluentAssertions;
using GymApp.Common.Application.Media;
using GymApp.Common.Infrastructure.Media;
using Microsoft.Extensions.Configuration;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>
/// Photo files as phones make them, on a real folder: the picture is kept, what the camera wrote
/// beside it (where and when it was taken, with which phone) is not, also for files stored before.
/// </summary>
public sealed class StoredPhotoTests : IDisposable
{
    private readonly string _root = Directory.CreateTempSubdirectory("photos").FullName;
    private readonly LocalDiskMediaStorage _storage;

    public StoredPhotoTests() =>
        _storage = new LocalDiskMediaStorage(new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?> { ["Media:StorageRoot"] = _root })
            .Build());

    public void Dispose() => Directory.Delete(_root, recursive: true);

    private static byte[] Photo(string name) => File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Photos", name));

    private async Task<string> Save(byte[] photo) =>
        (await _storage.SaveAsync(new MediaUpload(Guid.NewGuid(), "progress-photos", new MemoryStream(photo)))).Value.Key;

    private async Task<byte[]> Open(string key)
    {
        await using var content = (await _storage.OpenAsync(key))!.Content;
        using var memory = new MemoryStream();
        await content.CopyToAsync(memory);
        return memory.ToArray();
    }

    private static bool Has(byte[] file, string text) => file.AsSpan().IndexOf(Encoding.ASCII.GetBytes(text)) >= 0;

    public static TheoryData<string, string> CameraFiles => new()
    {
        { "iphone.jpg", "Apple" },
        { "android.jpg", "Cairo gym" },
        { "progressive.jpg", "Apple" },
        { "motion_photo.jpg", "MotionPhoto_Data" },
        { "screenshot.png", "30.0277" },
        { "photo.webp", "30.0277" },
    };

    [Theory]
    [MemberData(nameof(CameraFiles))]
    public async Task What_the_camera_wrote_is_not_kept(string name, string written)
    {
        var photo = Photo(name);
        Has(photo, written).Should().BeTrue("the sample has it");

        var key = await Save(photo);

        var kept = await File.ReadAllBytesAsync(Path.Combine(_root, key));
        Has(kept, written).Should().BeFalse();
        Has(kept, "2026:").Should().BeFalse();
        (await Open(key)).Should().Equal(kept);
    }

    [Theory]
    [MemberData(nameof(CameraFiles))]
    public async Task A_file_stored_before_is_cleaned_when_it_is_read(string name, string written)
    {
        var key = await Save(Photo(name));
        await File.WriteAllBytesAsync(Path.Combine(_root, key), Photo(name));

        Has(await Open(key), written).Should().BeFalse();
    }

    // A phone held upright stores the picture lying down and says so in the part that goes.
    [Fact]
    public async Task A_photo_keeps_its_way_up_and_its_colours()
    {
        var kept = await Open(await Save(Photo("iphone.jpg")));

        kept.AsSpan().IndexOf(new byte[] { 0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, 0x06 }).Should().BePositive();
        Has(kept, "ICC_PROFILE").Should().BeTrue();
    }

    [Fact]
    public async Task The_picture_itself_is_untouched()
    {
        var plain = Photo("chat_app.jpg");
        (await Open(await Save(plain))).Should().Equal(plain);

        var scan = new byte[] { 0xFF, 0xDA };
        var original = Photo("android.jpg");
        var kept = await Open(await Save(original));
        kept[kept.AsSpan().IndexOf(scan)..].Should().Equal(original[original.AsSpan().IndexOf(scan)..]);
    }

    [Fact]
    public async Task A_broken_file_is_stored_as_it_came()
    {
        var cut = Photo("iphone.jpg")[..90];

        (await Open(await Save(cut))).Should().Equal(cut);

        byte[] noLength = [0xFF, 0xD8, 0xFF, 0xE2, 0x00, 0x00, 0xFF, 0xD9];
        (await Open(await Save(noLength))).Should().Equal(noLength);
    }
}
