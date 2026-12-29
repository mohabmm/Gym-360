using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;

namespace GymApp.Modules.Identity.Application.Services;

/// <summary>
/// Whom a phone or an email belongs to when somebody is added. A person who deleted their account and
/// comes back gets a new one: the old is never opened again, but it kept their phone and email, so the
/// desk could not add them at all.
/// </summary>
internal sealed class LivingAccount
{
    private readonly IIdentityUnitOfWork _unitOfWork;

    public LivingAccount(IIdentityUnitOfWork unitOfWork) => _unitOfWork = unitOfWork;

    /// <summary>The account itself, or null when there is none or it was deleted: then its phone and email are free.</summary>
    public async Task<User?> OrFreeAsync(User? holder, CancellationToken cancellationToken)
    {
        if (holder is not { Status: UserStatus.Deleted })
            return holder;

        // Saved on its own: both are unique, so the new account can only be written after.
        holder.GiveUpContacts();
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return null;
    }
}
