using GymApp.Common.Application.Media;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>Voice uploads are recognised by their bytes, and only generated keys are ever opened.</summary>
public sealed class AudioRulesTests
{
    [Fact]
    public void Audio_type_comes_from_the_bytes()
    {
        AudioRules.DetectAudioType(new byte[] { 0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x4D, 0x34, 0x41, 0x20 }).Should().Be("audio/mp4");
        AudioRules.DetectAudioType("OggS\0\0"u8).Should().Be("audio/ogg");
        AudioRules.DetectAudioType("RIFF\0\0\0\0WAVE"u8).Should().Be("audio/wav");
        AudioRules.DetectAudioType("ID3\u0004"u8).Should().Be("audio/mpeg");
        AudioRules.DetectAudioType(new byte[] { 0xFF, 0xF1, 0x50 }).Should().Be("audio/aac");
        AudioRules.DetectAudioType("RIFF\0\0\0\0WEBP"u8).Should().BeNull();
        AudioRules.DetectAudioType("hello"u8).Should().BeNull();
    }

    [Fact]
    public void Generated_keys_are_valid_and_anything_else_is_refused()
    {
        var key = AudioRules.NewKey(Guid.NewGuid(), "voice-notes", "audio/mp4");

        AudioRules.IsValidKey(key).Should().BeTrue();
        key.Should().EndWith(".m4a");
        AudioRules.ContentTypeOf(key).Should().Be("audio/mp4");
        AudioRules.IsValidKey("../../etc/passwd").Should().BeFalse();
        AudioRules.IsValidKey($"{Guid.NewGuid():N}/voice-notes/../../x.m4a").Should().BeFalse();
        AudioRules.IsValidKey($"{Guid.NewGuid():N}/voice-notes/{Guid.NewGuid():N}.jpg").Should().BeFalse();
    }
}
