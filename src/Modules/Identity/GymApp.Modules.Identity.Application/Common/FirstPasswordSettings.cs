using GymApp.Modules.Identity.Domain.Entities;

namespace GymApp.Modules.Identity.Application.Common;

/// <summary>
/// The super admin's two switches about first passwords (Settings, Security). Off and on until he
/// changes them, which he does when real gyms start: then each person gets a password of their own
/// and nobody can put off choosing a new one.
/// </summary>
/// <param name="OwnForEach">Each new person starts with a random password of their own, not the shared one.</param>
/// <param name="CanSkip">The "choose a new password" screen at the first sign-in has a skip.</param>
public sealed record FirstPasswordSettings(bool OwnForEach, bool CanSkip)
{
    public const string OwnForEachKey = "security.ownFirstPassword";
    public const string CanSkipKey = "security.canSkipNewPassword";

    public static FirstPasswordSettings From(IReadOnlyList<PlatformSetting> saved) =>
        new(IsOn(saved, OwnForEachKey, fallback: false), IsOn(saved, CanSkipKey, fallback: true));

    private static bool IsOn(IReadOnlyList<PlatformSetting> saved, string key, bool fallback) =>
        bool.TryParse(saved.FirstOrDefault(s => s.Key == key)?.Value, out var on) ? on : fallback;
}
