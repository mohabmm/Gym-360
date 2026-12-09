using System.Text.RegularExpressions;
using GymApp.Common.Domain;

namespace GymApp.Common.Application.Media;

/// <summary>What an upload may be and how keys look. Keys never come from user input.</summary>
public static partial class MediaRules
{
    public const long MaxBytes = 8 * 1024 * 1024;

    public static readonly Error TooLarge = new("Media.TooLarge", "The image must be 8 MB or smaller.");
    public static readonly Error UnsupportedType = new("Media.UnsupportedType", "Only JPEG, PNG or WebP images are accepted.");
    public static readonly Error Empty = new("Media.Empty", "The file is empty.");
    public static readonly Error InvalidCategory = new("Media.InvalidCategory", "Unknown media category.");

    /// <summary>Accepted images: content type, then its signature (offset, bytes) — every part must match.</summary>
    private static readonly (string ContentType, (int Offset, byte[] Bytes)[] Signature)[] Signatures =
    {
        ("image/jpeg", new[] { (0, new byte[] { 0xFF, 0xD8, 0xFF }) }),
        ("image/png", new[] { (0, new byte[] { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A }) }),
        ("image/webp", new[] { (0, "RIFF"u8.ToArray()), (8, "WEBP"u8.ToArray()) }),
    };

    /// <summary>The image type from the first bytes (not the file name or header the client sent).</summary>
    public static string? DetectImageType(ReadOnlySpan<byte> head)
    {
        foreach (var (contentType, signature) in Signatures)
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

    public static string ExtensionFor(string contentType) => contentType switch
    {
        "image/png" => "png",
        "image/webp" => "webp",
        _ => "jpg",
    };

    public static string ContentTypeOf(string key) => Path.GetExtension(key) switch
    {
        ".png" => "image/png",
        ".webp" => "image/webp",
        _ => "image/jpeg",
    };

    public static bool IsValidCategory(string category) => CategoryPattern().IsMatch(category);

    /// <summary>{gymId:N}/{category}/{id:N}.{jpg|png|webp}: nothing else is ever opened.</summary>
    public static bool IsValidKey(string key) => KeyPattern().IsMatch(key);

    public static string NewKey(Guid gymId, string category, string contentType) =>
        $"{gymId:N}/{category}/{Guid.NewGuid():N}.{ExtensionFor(contentType)}";

    [GeneratedRegex("^[a-z][a-z-]{1,30}$")]
    private static partial Regex CategoryPattern();

    [GeneratedRegex("^[0-9a-f]{32}/[a-z][a-z-]{1,30}/[0-9a-f]{32}\\.(jpg|png|webp)$")]
    private static partial Regex KeyPattern();
}
