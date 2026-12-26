using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Identity.Application.Services;

internal sealed class UserProfileUpdater : IUserProfileUpdater
{
    private readonly IUserRepository _userRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;

    public UserProfileUpdater(IUserRepository userRepository, IIdentityUnitOfWork unitOfWork)
    {
        _userRepository = userRepository;
        _unitOfWork = unitOfWork;
    }

    public async Task<UserProfileUpdateOutcome> UpdateAsync(
        Guid userId,
        UserProfileChanges changes,
        CancellationToken cancellationToken = default)
    {
        var user = await _userRepository.GetByIdAsync(userId, cancellationToken);
        if (user is null) return UserProfileUpdateOutcome.UserNotFound;

        // The phone is checked before anything is applied, so a refused phone saves nothing
        // (not even the name that came with it).
        var phone = PhoneEdit.Read(changes.Phone, user.PhoneNumber);
        if (phone.IsInvalid) return UserProfileUpdateOutcome.InvalidPhone;
        if (await IsTakenByAnotherUserAsync(phone.NewNumber, user, cancellationToken))
            return UserProfileUpdateOutcome.PhoneTaken;

        ApplyNameChanges(user, changes);
        if (phone.NewNumber is not null)
            user.ChangePhoneNumber(phone.NewNumber);

        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return UserProfileUpdateOutcome.Updated;
    }

    private async Task<bool> IsTakenByAnotherUserAsync(
        PhoneNumber? newNumber, User user, CancellationToken cancellationToken)
    {
        if (newNumber is null)
            return false;

        var holder = await _userRepository.GetByPhoneAsync(newNumber, cancellationToken);
        return holder is not null && holder.Id != user.Id;
    }

    private static void ApplyNameChanges(User user, UserProfileChanges changes)
    {
        if (changes.FirstName is null && changes.LastName is null)
            return;

        user.UpdateProfile(new UserProfile(
            changes.FirstName ?? user.FirstName,
            changes.LastName ?? user.LastName,
            user.ProfilePhotoUrl,
            user.DateOfBirth,
            user.Language));
    }
}
