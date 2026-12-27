using GymApp.Common.Domain;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Errors;

namespace GymApp.Modules.Identity.Application.Common;

/// <summary>
/// The one check for a code typed by someone who is not signed in. The caller saves whatever the
/// answer is: a wrong guess is counted on the code, and that count is what stops a program from
/// trying all six-digit codes.
/// </summary>
internal static class OtpCheck
{
    /// <summary>Null when the typed code is the one last sent, still valid and not used before.</summary>
    public static Error? Use(OtpCode? sent, string typed) => sent switch
    {
        null => UserErrors.InvalidOtp,
        { IsExpired: true } => UserErrors.OtpExpired,
        _ => sent.TryUse(typed) ? null : UserErrors.InvalidOtp,
    };
}
