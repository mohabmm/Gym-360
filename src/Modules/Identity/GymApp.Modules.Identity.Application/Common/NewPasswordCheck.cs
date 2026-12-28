using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Errors;

namespace GymApp.Modules.Identity.Application.Common;

/// <summary>A new password has to be new: not the one they have now, and not the shared first one.</summary>
internal static class NewPasswordCheck
{
    /// <summary>Why it is refused, or null when they may have it.</summary>
    public static Error? Refusal(string newPassword, User user, IPasswordHasher hasher)
    {
        if (StaffCreatedAccount.IsShared(newPassword))
            return UserErrors.PasswordIsTheSharedOne;

        return hasher.Verify(newPassword, user.PasswordHash) ? UserErrors.PasswordNotChanged : null;
    }
}
