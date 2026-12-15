using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Modules.Identity.Application.Commands.UpdateMemberByStaff;

internal sealed class UpdateMemberByStaffCommandHandler : ICommandHandler<UpdateMemberByStaffCommand>
{
    private readonly IUserRepository _userRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;

    public UpdateMemberByStaffCommandHandler(IUserRepository userRepository, IIdentityUnitOfWork unitOfWork)
    {
        _userRepository = userRepository;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result> Handle(UpdateMemberByStaffCommand request, CancellationToken cancellationToken)
    {
        var user = await _userRepository.GetByIdAsync(request.MemberId, cancellationToken);

        // Staff may only edit trainees of their own gym; anyone else reads as not found.
        if (user is null || !IsTraineeAt(user, request.GymId))
            return Result.Failure(UserErrors.NotFound(request.MemberId));

        if (!string.IsNullOrWhiteSpace(request.Phone))
        {
            var phoneResult = await ChangePhoneAsync(user, request.Phone, cancellationToken);
            if (phoneResult.IsFailure)
                return phoneResult;
        }

        ApplyNames(user, request.FirstName, request.LastName);

        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }

    private static void ApplyNames(User user, string? firstName, string? lastName)
    {
        if (firstName is null && lastName is null)
            return;

        user.UpdateProfile(new UserProfile(
            firstName?.Trim() ?? user.FirstName,
            lastName?.Trim() ?? user.LastName,
            user.ProfilePhotoUrl,
            user.DateOfBirth,
            user.Language));
    }

    private static bool IsTraineeAt(User user, Guid gymId) =>
        user.Role == UserRole.Trainee && user.GymMemberships.Any(m => m.GymId == gymId);

    private async Task<Result> ChangePhoneAsync(User user, string rawPhone, CancellationToken cancellationToken)
    {
        var phoneResult = PhoneNumber.Create(MemberPhoneNormalizer.Normalize(rawPhone));
        if (phoneResult.IsFailure)
            return Result.Failure(phoneResult.Error);

        if (phoneResult.Value.Equals(user.PhoneNumber))
            return Result.Success();

        var other = await _userRepository.GetByPhoneAsync(phoneResult.Value, cancellationToken);
        if (other is not null && other.Id != user.Id)
        {
            return Result.Failure(other.Role == UserRole.Trainee
                ? UserErrors.MemberPhoneAlreadyExists
                : UserErrors.PhoneReservedForOtherRole);
        }

        user.ChangePhoneNumber(phoneResult.Value);
        return Result.Success();
    }
}
