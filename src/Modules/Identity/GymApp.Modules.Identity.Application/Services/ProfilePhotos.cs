using GymApp.Common.Application.Media;

namespace GymApp.Modules.Identity.Application.Services;

/// <summary>
/// Where a profile picture is kept, and the address the apps read it at. The address opens without a
/// sign-in, like the pictures of any app's profile; its last part is random, and nothing lists it.
/// </summary>
public static class ProfilePhotos
{
    public const string Category = "profile-photos";
    public const string Route = "/api/v1/identity/photos";

    public static string AddressOf(StoredMedia stored)
    {
        var parts = stored.Key.Split('/');
        return $"{Route}/{parts[0]}/{parts[^1]}";
    }

    /// <summary>
    /// The address the profile form sends back. Apps not updated yet send all they read, so an address of ours
    /// only says "the picture stays": a new one is uploaded. Anybody else's is not taken either.
    /// </summary>
    public static string? Kept(string? current, string? sent) =>
        sent is null || sent.Contains(Route + "/", StringComparison.OrdinalIgnoreCase) ? current : sent;

    public static string KeyOf(string gym, string file) => $"{gym}/{Category}/{file}";

    /// <summary>The key behind an address this class made; null for a picture kept somewhere else.</summary>
    public static string? KeyBehind(string? address)
    {
        if (address?.StartsWith(Route + "/", StringComparison.Ordinal) != true)
            return null;

        var parts = address[(Route.Length + 1)..].Split('/');
        return parts.Length == 2 ? KeyOf(parts[0], parts[1]) : null;
    }
}
