using System.Buffers.Binary;
using System.Text;

namespace GymApp.Common.Application.Media;

/// <summary>A PNG is a list of named chunks: length, name, data, checksum.</summary>
internal static class PngMetadata
{
    private const int SignatureLength = 8;
    private const int AroundData = 12;
    private static readonly HashSet<string> Notes = ["eXIf", "tEXt", "iTXt", "zTXt", "tIME"];

    public static byte[] Remove(byte[] png)
    {
        var kept = new List<ReadOnlyMemory<byte>>();
        var at = SignatureLength;
        while (at + AroundData <= png.Length)
        {
            var length = AroundData + (long)BinaryPrimitives.ReadUInt32BigEndian(png.AsSpan(at));
            if (at + length > png.Length)
                return png;
            var name = Encoding.ASCII.GetString(png, at + 4, 4);
            if (!Notes.Contains(name))
                kept.Add(png.AsMemory(at, (int)length));
            if (name == "IEND")
                return ImageMetadata.Join(png, SignatureLength, kept);
            at += (int)length;
        }
        return png;
    }
}

/// <summary>A WebP is a RIFF file: a header with the whole length, then named chunks of even length.</summary>
internal static class WebPMetadata
{
    private const int HeaderLength = 12;
    private const int FlagsAt = 8;
    private const byte HasExifOrXmp = 0x08 | 0x04;
    private static readonly HashSet<string> Notes = ["EXIF", "XMP "];

    public static byte[] Remove(byte[] webp)
    {
        var kept = new List<ReadOnlyMemory<byte>>();
        var at = HeaderLength;
        while (at + 8 <= webp.Length)
        {
            var data = BinaryPrimitives.ReadUInt32LittleEndian(webp.AsSpan(at + 4));
            var length = 8 + (long)data + (data % 2);
            if (at + length > webp.Length)
                return webp;
            var name = Encoding.ASCII.GetString(webp, at, 4);
            if (!Notes.Contains(name))
                kept.Add(name == "VP8X" ? WithoutNotesFlag(webp.AsSpan(at, (int)length)) : webp.AsMemory(at, (int)length));
            at += (int)length;
        }

        var clean = ImageMetadata.Join(webp, HeaderLength, kept);
        BinaryPrimitives.WriteUInt32LittleEndian(clean.AsSpan(4), (uint)clean.Length - 8);
        return clean;
    }

    private static ReadOnlyMemory<byte> WithoutNotesFlag(ReadOnlySpan<byte> chunk)
    {
        var copy = chunk.ToArray();
        copy[FlagsAt] &= unchecked((byte)~HasExifOrXmp);
        return copy;
    }
}
