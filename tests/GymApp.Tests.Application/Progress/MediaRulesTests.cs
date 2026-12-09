using GymApp.Common.Application.Media;

namespace GymApp.Tests.Application.Progress;

/// <summary>Uploads are recognised by their bytes, and only generated keys are ever opened.</summary>
public sealed class MediaRulesTests
{
    [Fact]
    public void Image_type_comes_from_the_bytes()
    {
        MediaRules.DetectImageType(new byte[] { 0xFF, 0xD8, 0xFF, 0xE0 }).Should().Be("image/jpeg");
        MediaRules.DetectImageType(new byte[] { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A }).Should().Be("image/png");
        MediaRules.DetectImageType("RIFF\0\0\0\0WEBP"u8).Should().Be("image/webp");
        MediaRules.DetectImageType("<svg onload=x>"u8).Should().BeNull();
    }

    [Fact]
    public void Generated_keys_are_valid_and_anything_else_is_refused()
    {
        var key = MediaRules.NewKey(Guid.NewGuid(), "progress-photos", "image/png");

        MediaRules.IsValidKey(key).Should().BeTrue();
        key.Should().EndWith(".png");
        MediaRules.IsValidKey("../../etc/passwd").Should().BeFalse();
        MediaRules.IsValidKey($"{Guid.NewGuid():N}/progress-photos/../../x.jpg").Should().BeFalse();
        MediaRules.IsValidCategory("Progress Photos").Should().BeFalse();
    }
}
