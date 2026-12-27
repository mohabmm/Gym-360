using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Modules.Identity.Application.Common;

/// <summary>One phone, one account: shared by the desk's member edit and a person's own profile edit.</summary>
internal static class PhoneOwnership
{
    public static async Task<bool> IsUsedByAnotherAsync(
        this IUserRepository users, PhoneNumber? newNumber, User user, CancellationToken cancellationToken)
    {
        if (newNumber is null)
            return false;

        var holder = await users.GetByPhoneAsync(newNumber, cancellationToken);
        return holder is not null && holder.Id != user.Id;
    }
}
