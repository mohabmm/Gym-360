using GymApp.Modules.Identity.Domain.Enums;

namespace GymApp.Modules.Identity.Application.Commands.RegisterUser;

/// <summary>
/// The only roles a person may give themselves through the anonymous register
/// endpoint: the member app and the coach app are the two apps with a sign-up
/// screen. Owner, staff and platform-admin accounts are created by an
/// authorised user through their own commands, never by self-registration.
/// Matching is by exact name (any letter case) on purpose: Enum.TryParse would
/// also accept numeric forms such as "4" and so let anyone pick PlatformAdmin.
/// </summary>
internal static class SelfRegistrationRole
{
    private static readonly Dictionary<string, UserRole> Allowed = new(StringComparer.OrdinalIgnoreCase)
    {
        [nameof(UserRole.Trainee)] = UserRole.Trainee,
        [nameof(UserRole.Trainer)] = UserRole.Trainer
    };

    public const string NotAllowedMessage = "Role must be Trainee or Trainer.";

    public static bool IsAllowed(string? value) => TryParse(value, out _);

    public static bool TryParse(string? value, out UserRole role)
    {
        role = default;
        return value is not null && Allowed.TryGetValue(value, out role);
    }
}
