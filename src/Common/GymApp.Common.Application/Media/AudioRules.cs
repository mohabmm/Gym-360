using System.Text.RegularExpressions;
using GymApp.Common.Domain;

namespace GymApp.Common.Application.Media;

/// <summary>What a voice upload may be and how its keys look. Keys never come from user input.</summary>
public static partial class AudioRules
{
    /// <summary>About five minutes of phone-quality AAC.</summary>
    public const long MaxBytes = 10 * 1024 * 1024;

    public static readonly Error TooLarge = new("Audio.TooLarge", "The recording must be 10 MB or smaller.");
    public static readonly Error UnsupportedType = new("Audio.UnsupportedType", "Only M4A, AAC, MP3, OGG, WebM or WAV recordings are accepted.");
    public static readonly Error Empty = new("Audio.Empty", "The recording is empty.");
    public static readonly Error InvalidCategory = new("Audio.InvalidCategory", "Unknown audio category.");

    /// <summary>Accepted audio: content type and extension, then its signature (offset, bytes) — every part must match.</summary>
    private static readonly (string ContentType, string Extension, (int Offset, byte[] Bytes)[] Signature)[] Signatures =
    {
        ("audio/mp4", "m4a", new[] { (4, "ftyp"u8.ToArray()) }),
        ("audio/ogg", "ogg", new[] { (0, "OggS"u8.ToArray()) }),
        ("audio/webm", "webm", new[] { (0, new byte[] { 0x1A, 0x45, 0xDF, 0xA3 }) }),
        ("audio/wav", "wav", new[] { (0, "RIFF"u8.ToArray()), (8, "WAVE"u8.ToArray()) }),
        ("audio/mpeg", "mp3", new[] { (0, "ID3"u8.ToArray()) }),
        ("audio/mpeg", "mp3", new[] { (0, new byte[] { 0xFF, 0xFB }) }),
        ("audio/mpeg", "mp3", new[] { (0, new byte[] { 0xFF, 0xF3 }) }),
        ("audio/mpeg", "mp3", new[] { (0, new byte[] { 0xFF, 0xF2 }) }),
        ("audio/aac", "aac", new[] { (0, new byte[] { 0xFF, 0xF1 }) }),
        ("audio/aac", "aac", new[] { (0, new byte[] { 0xFF, 0xF9 }) }),
    };

    /// <summary>The audio type from the first bytes (not the file name or header the client sent).</summary>
    public static string? DetectAudioType(ReadOnlySpan<byte> head)
    {
        foreach (var (contentType, _, signature) in Signatures)
        {
            if (Matches(head, signature))
                return contentType;
        }
        return null;
    }

    private static bool Matches(ReadOnlySpan<byte> head, (int Offset, byte[] Bytes)[] signature)
    {
        foreach (var (offset, bytes) in signature)
        {
            var end = offset + bytes.Length;
            if (head.Length < end || !head[offset..end].SequenceEqual(bytes))
                return false;
        }
        return true;
    }

    public static string ExtensionFor(string contentType) =>
        Signatures.First(s => s.ContentType == contentType).Extension;

    public static string ContentTypeOf(string key) => Path.GetExtension(key) switch
    {
        ".ogg" => "audio/ogg",
        ".webm" => "audio/webm",
        ".wav" => "audio/wav",
        ".mp3" => "audio/mpeg",
        ".aac" => "audio/aac",
        _ => "audio/mp4",
    };

    public static bool IsValidCategory(string category) => CategoryPattern().IsMatch(category);

    /// <summary>{gymId:N}/{category}/{id:N}.{m4a|ogg|webm|wav|mp3|aac}: nothing else is ever opened.</summary>
    public static bool IsValidKey(string key) => KeyPattern().IsMatch(key);

    public static string NewKey(Guid gymId, string category, string contentType) =>
        $"{gymId:N}/{category}/{Guid.NewGuid():N}.{ExtensionFor(contentType)}";

    [GeneratedRegex("^[a-z][a-z-]{1,30}$")]
    private static partial Regex CategoryPattern();

    [GeneratedRegex("^[0-9a-f]{32}/[a-z][a-z-]{1,30}/[0-9a-f]{32}\\.(m4a|ogg|webm|wav|mp3|aac)$")]
    private static partial Regex KeyPattern();
}
