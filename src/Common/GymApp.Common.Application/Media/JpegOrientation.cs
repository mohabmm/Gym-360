using System.Buffers.Binary;

namespace GymApp.Common.Application.Media;

/// <summary>Which way up a JPEG is shown: one number in the camera's notes (Exif tag 0x0112).</summary>
internal static class JpegOrientation
{
    private const int HeaderLength = 10; // marker, length, "Exif\0\0"
    private const int EntryLength = 12;
    private const ushort Tag = 0x0112;
    private const ushort Upright = 1;
    private const ushort Last = 8;

    /// <summary>Whether the segment holds a camera's notes; an editing app's own use the same marker.</summary>
    public static bool IsIn(ReadOnlySpan<byte> segment) =>
        segment.Length >= HeaderLength + 8 && segment[4..].StartsWith("Exif"u8);

    /// <summary>The way up in the camera's notes; null when it is missing, upright or unreadable.</summary>
    public static ushort? Find(ReadOnlySpan<byte> segment)
    {
        var notes = segment[HeaderLength..];
        var bigEndian = notes[0] == 'M';
        var at = (int)Math.Min(Read32(notes[4..], bigEndian), int.MaxValue / 2);
        if (at + 2 > notes.Length)
            return null;

        for (var left = Read16(notes[at..], bigEndian); left > 0; left--)
        {
            var entry = at + 2 + ((left - 1) * EntryLength);
            if (entry + EntryLength <= notes.Length && Read16(notes[entry..], bigEndian) == Tag)
                return Turned(Read16(notes[(entry + 8)..], bigEndian));
        }
        return null;
    }

    /// <summary>An Exif segment that holds nothing but the way up.</summary>
    public static byte[] Only(ushort wayUp) =>
    [
        0xFF, 0xE1, 0x00, 0x22, .. "Exif\0\0"u8, .. "MM"u8, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08,
        0x00, 0x01, 0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, (byte)wayUp, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00,
    ];

    private static ushort? Turned(ushort value) => value is > Upright and <= Last ? value : null;

    private static ushort Read16(ReadOnlySpan<byte> at, bool bigEndian) =>
        bigEndian ? BinaryPrimitives.ReadUInt16BigEndian(at) : BinaryPrimitives.ReadUInt16LittleEndian(at);

    private static uint Read32(ReadOnlySpan<byte> at, bool bigEndian) =>
        bigEndian ? BinaryPrimitives.ReadUInt32BigEndian(at) : BinaryPrimitives.ReadUInt32LittleEndian(at);
}
