using System.Buffers.Binary;

namespace GymApp.Common.Application.Media;

/// <summary>A JPEG is a list of segments; the camera's notes sit in the APPn and comment ones.</summary>
internal static class JpegMetadata
{
    private const byte App0 = 0xE0;
    private const byte Exif = 0xE1;
    private const byte ColourProfile = 0xE2;
    private const byte AdobeColours = 0xEE;
    private const byte App15 = 0xEF;
    private const byte Comment = 0xFE;
    private const byte Scan = 0xDA;
    private const byte End = 0xD9;

    private readonly record struct Segment(byte Marker, ReadOnlyMemory<byte> Bytes);

    public static byte[] Remove(byte[] jpeg)
    {
        var segments = Read(jpeg);
        return segments is null ? jpeg : ImageMetadata.Join(jpeg, 2, segments.SelectMany(Kept));
    }

    private static IEnumerable<ReadOnlyMemory<byte>> Kept(Segment segment)
    {
        if (segment.Marker == Exif && JpegOrientation.Find(segment.Bytes.Span) is { } wayUp)
            yield return JpegOrientation.Only(wayUp);
        else if (IsPicture(segment))
            yield return segment.Bytes;
    }

    private static bool IsPicture(Segment segment) => segment.Marker switch
    {
        App0 or AdobeColours => true,
        ColourProfile => segment.Bytes.Span[4..].StartsWith("ICC_PROFILE"u8),
        Comment => false,
        _ => segment.Marker is < App0 or > App15,
    };

    /// <summary>The segments up to the end of the picture (what follows it is dropped); null when broken.</summary>
    private static List<Segment>? Read(byte[] jpeg)
    {
        var segments = new List<Segment>();
        var at = 2;
        while (at + 2 <= jpeg.Length && jpeg[at] == 0xFF)
        {
            var marker = jpeg[at + 1];
            var end = EndOf(jpeg, at);
            if (end > jpeg.Length)
                return null;
            segments.Add(new Segment(marker, jpeg.AsMemory(at, end - at)));
            if (marker == End)
                return segments;
            at = end;
        }
        return null;
    }

    private static int EndOf(byte[] jpeg, int at)
    {
        if (jpeg[at + 1] == End)
            return at + 2;
        if (at + 4 > jpeg.Length)
            return int.MaxValue;
        var length = BinaryPrimitives.ReadUInt16BigEndian(jpeg.AsSpan(at + 2));
        if (length < 2) // it counts its own two bytes
            return int.MaxValue;
        var end = at + 2 + length;
        return jpeg[at + 1] == Scan ? EndOfScan(jpeg, end) : end;
    }

    /// <summary>The picture's own data runs until a marker that is not an escaped byte or a restart.</summary>
    private static int EndOfScan(byte[] jpeg, int at)
    {
        for (; at + 1 < jpeg.Length; at++)
        {
            if (jpeg[at] == 0xFF && jpeg[at + 1] is not (0x00 or 0xFF or (>= 0xD0 and <= 0xD7)))
                return at;
        }
        return int.MaxValue;
    }
}
