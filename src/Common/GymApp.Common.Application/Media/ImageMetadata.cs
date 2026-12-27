namespace GymApp.Common.Application.Media;

/// <summary>
/// Takes out of an image file what the camera or an app wrote beside the picture: the place, the
/// time, the phone, comments. The picture is not re-encoded. A JPEG keeps its way up and its colour
/// profile, which are needed to show it right. A file that breaks before the picture starts
/// comes back unchanged.
/// </summary>
public static class ImageMetadata
{
    public static byte[] Remove(byte[] image, string contentType) => contentType switch
    {
        "image/png" => PngMetadata.Remove(image),
        "image/webp" => WebPMetadata.Remove(image),
        _ => JpegMetadata.Remove(image),
    };

    /// <summary>The parts of <paramref name="file"/> named by <paramref name="kept"/>, after its first bytes.</summary>
    internal static byte[] Join(byte[] file, int headLength, IEnumerable<ReadOnlyMemory<byte>> kept)
    {
        using var clean = new MemoryStream(file.Length);
        clean.Write(file, 0, Math.Min(headLength, file.Length));
        foreach (var part in kept)
            clean.Write(part.Span);
        return clean.ToArray();
    }
}
