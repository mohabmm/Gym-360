using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using DomainEntities = GymApp.Modules.Identity.Domain.Entities;

namespace GymApp.Modules.Identity.Application.Commands.CreateMemberByStaff;

internal sealed class CreateMemberByStaffCommandHandler : ICommandHandler<CreateMemberByStaffCommand, CreateMemberByStaffResult>
{
    private readonly IUserRepository _userRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly FirstPasswordIssuer _firstPasswords;
    private readonly LivingAccount _living;

    public CreateMemberByStaffCommandHandler(
        IUserRepository userRepository,
        IIdentityUnitOfWork unitOfWork,
        FirstPasswordIssuer firstPasswords,
        LivingAccount living)
    {
        _userRepository = userRepository;
        _unitOfWork = unitOfWork;
        _firstPasswords = firstPasswords;
        _living = living;
    }

    public async Task<Result<CreateMemberByStaffResult>> Handle(CreateMemberByStaffCommand request, CancellationToken cancellationToken)
    {
        var phoneResult = PhoneNumber.Create(MemberPhoneNormalizer.Normalize(request.Phone));
        if (phoneResult.IsFailure)
            return Result.Failure<CreateMemberByStaffResult>(phoneResult.Error);

        // staff-create is strictly for NEW people. If the phone/email already maps to
        // an account we must NOT reuse it: silently returning the existing user made
        // the staff-entered name/email vanish and surfaced a different person's identity
        // (the reported bug). For an existing trainee we reject with 409 + a hint to use
        // "Add existing member" (staff-link-existing). For a non-trainee we reject too,
        // to avoid clobbering an owner/admin/trainer login.
        var existingByPhone = await _living.OrFreeAsync(
            await _userRepository.GetByPhoneAsync(phoneResult.Value, cancellationToken), cancellationToken);
        if (existingByPhone is not null)
        {
            return Result.Failure<CreateMemberByStaffResult>(existingByPhone.Role == UserRole.Trainee
                ? UserErrors.MemberPhoneAlreadyExists
                : UserErrors.PhoneReservedForOtherRole);
        }

        // Required by the validator: the member signs in with it.
        var emailResult = Email.Create(request.Email!.Trim());
        if (emailResult.IsFailure)
            return Result.Failure<CreateMemberByStaffResult>(emailResult.Error);

        var existingByEmail = await _living.OrFreeAsync(
            await _userRepository.GetByEmailAsync(emailResult.Value, cancellationToken), cancellationToken);
        if (existingByEmail is not null)
        {
            return Result.Failure<CreateMemberByStaffResult>(existingByEmail.Role == UserRole.Trainee
                ? UserErrors.MemberEmailAlreadyExists
                : UserErrors.EmailReservedForOtherRole);
        }

        var firstPassword = await _firstPasswords.ForNewAccountAsync(cancellationToken);

        var user = DomainEntities.User.Create(
            new NewUserDetails
            {
                Email = emailResult.Value,
                PhoneNumber = phoneResult.Value,
                PasswordHash = firstPassword.Hash,
                PasswordGivenByOthers = true,
                FirstName = request.FirstName.Trim(),
                LastName = request.LastName?.Trim() ?? "",
                Gender = Gender.Male,
                NationalId = request.NationalId
            },
            UserRole.Trainee);

        user.Activate();

        await _userRepository.AddAsync(user, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(new CreateMemberByStaffResult(user.Id, firstPassword.Text));
    }
}
