using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Modules.Identity.Application.Abstractions;

namespace GymApp.Modules.Identity.Application.Commands.UpdateProfile;

internal sealed class UpdateProfileCommandHandler : ICommandHandler<UpdateProfileCommand>
{
    private readonly IUserRepository _userRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;

    public UpdateProfileCommandHandler(
        IUserRepository userRepository,
        IIdentityUnitOfWork unitOfWork)
    {
        _userRepository = userRepository;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result> Handle(UpdateProfileCommand request, CancellationToken cancellationToken)
    {
        var user = await _userRepository.GetByIdAsync(request.UserId, cancellationToken);
        if (user is null)
            return Result.Failure(UserErrors.NotFound(request.UserId));

        // The phone is checked before anything is applied, so a refused phone saves nothing.
        var phone = PhoneEdit.Read(request.Phone, user.PhoneNumber);
        if (phone.IsInvalid)
            return Result.Failure(UserErrors.InvalidPhoneNumber);

        if (await _userRepository.IsUsedByAnotherAsync(phone.NewNumber, user, cancellationToken))
            return Result.Failure(UserErrors.PhoneUsedByAnotherAccount);

        var firstName = request.FirstName ?? user.FirstName;
        var lastName = request.LastName ?? user.LastName;
        var profilePhotoUrl = request.ProfilePhotoUrl ?? user.ProfilePhotoUrl;

        var dateOfBirth = ParseDateOfBirthOr(request.DateOfBirth, user.DateOfBirth);
        var language = ParseLanguageOr(request.Language, user.Language);

        user.UpdateProfile(new UserProfile(firstName, lastName, profilePhotoUrl, dateOfBirth, language));

        if (phone.NewNumber is not null)
            user.ChangePhoneNumber(phone.NewNumber);
        if (TryReadGender(request.Gender, out var gender))
            user.ChangeGender(gender);

        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success();
    }

    // Unparseable / omitted values keep the current one.
    private static bool TryReadGender(string? raw, out Gender gender) =>
        Enum.TryParse(raw, ignoreCase: true, out gender) && Enum.IsDefined(gender);

    private static DateTime? ParseDateOfBirthOr(string? raw, DateTime? current) =>
        raw is not null && DateTime.TryParse(raw, out var parsed) ? parsed : current;

    private static Language ParseLanguageOr(string? raw, Language current) =>
        raw is not null && Enum.TryParse<Language>(raw, true, out var parsed) && Enum.IsDefined(parsed) ? parsed : current;
}
