using System.Buffers.Binary;
using System.Text;

namespace GymApp.Common.Application.Media;

/// <summary>One named part of a PNG or WebP, whole: its header, data and what follows them.</summary>
internal readonly record struct ImageChunk(string Name, ReadOnlyMemory<byte> Bytes);

/// <summary>A PNG is a list of named chunks: length, name, data, checksum.</summary>
internal static class PngMetadata
{
    private const int SignatureLength = 8;
    private const int AroundData = 12;
    private static readonly HashSet<string> Notes = ["eXIf", "tEXt", "iTXt", "zTXt", "tIME"];

    public static byte[] Remove(byte[] png) =>
        ImageMetadata.Join(png, SignatureLength, Read(png).Where(c => !Notes.Contains(c.Name)).Select(c => c.Bytes));

    /// <summary>Up to the last chunk, or to where the file was cut.</summary>
    private static IEnumerable<ImageChunk> Read(byte[] png)
    {
        var name = string.Empty;
        for (var at = SignatureLength; at + AroundData <= png.Length && name != "IEND";)
        {
            var length = Math.Min(AroundData + (long)BinaryPrimitives.ReadUInt32BigEndian(png.AsSpan(at)), png.Length - at);
            name = Encoding.ASCII.GetString(png, at + 4, 4);
            yield return new ImageChunk(name, png.AsMemory(at, (int)length));
            at += (int)length;
        }
    }
}

/// <summary>A WebP is a RIFF file: a header with the whole length, then named chunks of even length.</summary>
internal static class WebPMetadata
{
    private const int HeaderLength = 12;
    private const int ChunkHeader = 8;
    private const byte HasExifOrXmp = 0x08 | 0x04;
    private static readonly HashSet<string> Notes = ["EXIF", "XMP "];

    public static byte[] Remove(byte[] webp)
    {
        var clean = ImageMetadata.Join(
            webp, HeaderLength, Read(webp).Where(c => !Notes.Contains(c.Name)).Select(c => c.Name == "VP8X" ? WithoutNotesFlag(c.Bytes) : c.Bytes));
        BinaryPrimitives.WriteUInt32LittleEndian(clean.AsSpan(4), (uint)clean.Length - ChunkHeader);
        return clean;
    }

    /// <summary>Up to the length the header gives, or to where the file was cut.</summary>
    private static IEnumerable<ImageChunk> Read(byte[] webp)
    {
        var end = (int)Math.Min(ChunkHeader + (long)BinaryPrimitives.ReadUInt32LittleEndian(webp.AsSpan(4)), webp.Length);
        for (var at = HeaderLength; at + ChunkHeader <= end;)
        {
            var data = BinaryPrimitives.ReadUInt32LittleEndian(webp.AsSpan(at + 4));
            var length = Math.Min(ChunkHeader + (long)data + (data % 2), end - at);
            yield return new ImageChunk(Encoding.ASCII.GetString(webp, at, 4), webp.AsMemory(at, (int)length));
            at += (int)length;
        }
    }

    private static ReadOnlyMemory<byte> WithoutNotesFlag(ReadOnlyMemory<byte> chunk)
    {
        if (chunk.Length <= ChunkHeader)
            return chunk;
        var copy = chunk.ToArray();
        copy[ChunkHeader] &= unchecked((byte)~HasExifOrXmp);
        return copy;
    }
}
