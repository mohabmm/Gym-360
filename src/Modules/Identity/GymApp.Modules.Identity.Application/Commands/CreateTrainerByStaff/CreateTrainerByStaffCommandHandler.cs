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

namespace GymApp.Modules.Identity.Application.Commands.CreateTrainerByStaff;

/// <summary>
/// Only the account. The desk then adds the coach to the gym's list itself (POST gyms/{id}/trainers),
/// and that is where the plan's number of coaches is checked.
/// </summary>
internal sealed class CreateTrainerByStaffCommandHandler : ICommandHandler<CreateTrainerByStaffCommand, CreateTrainerByStaffResult>
{
    // Only a new account gets a first password. An existing trainer's is never reset here:
    // any gym could take over a coach of another gym just by entering their phone.

    private readonly IUserRepository _userRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly FirstPasswordIssuer _firstPasswords;
    private readonly TrainerEnrolment _enrolment;
    private readonly LivingAccount _living;

    public CreateTrainerByStaffCommandHandler(
        IUserRepository userRepository,
        IIdentityUnitOfWork unitOfWork,
        FirstPasswordIssuer firstPasswords,
        TrainerEnrolment enrolment,
        LivingAccount living)
    {
        _userRepository = userRepository;
        _unitOfWork = unitOfWork;
        _firstPasswords = firstPasswords;
        _enrolment = enrolment;
        _living = living;
    }

    public async Task<Result<CreateTrainerByStaffResult>> Handle(CreateTrainerByStaffCommand request, CancellationToken cancellationToken)
    {
        var phoneResult = PhoneNumber.Create(MemberPhoneNormalizer.Normalize(request.Phone));
        if (phoneResult.IsFailure)
            return Result.Failure<CreateTrainerByStaffResult>(phoneResult.Error);

        // Reuse only if existing user is already a Trainer (cross-gym scenario).
        // Reusing an Owner / Admin / Staff / Trainee account would silently
        // hand the caller someone else's identity to enroll as trainer.
        var existingByPhone = await _living.OrFreeAsync(
            await _userRepository.GetByPhoneAsync(phoneResult.Value, cancellationToken), cancellationToken);
        if (existingByPhone is not null)
            return await ReuseExistingAsync(existingByPhone, UserErrors.PhoneReservedForOtherRole, request.GymId, cancellationToken);

        // Required by the validator: the trainer signs in with it.
        var emailResult = Email.Create(request.Email!.Trim());
        if (emailResult.IsFailure)
            return Result.Failure<CreateTrainerByStaffResult>(emailResult.Error);

        var existingByEmail = await _living.OrFreeAsync(
            await _userRepository.GetByEmailAsync(emailResult.Value, cancellationToken), cancellationToken);
        if (existingByEmail is not null)
            return await ReuseExistingAsync(existingByEmail, UserErrors.EmailReservedForOtherRole, request.GymId, cancellationToken);

        var seat = await _enrolment.EnsureSeatAsync(request.GymId, cancellationToken);
        if (seat.IsFailure)
            return Result.Failure<CreateTrainerByStaffResult>(seat.Error);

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
                Gender = Gender.Male
            },
            UserRole.Trainer);

        user.Activate();

        var linkResult = user.LinkToGym(new() { GymId = request.GymId, Role = UserRole.Trainer });
        if (linkResult.IsFailure)
            return Result.Failure<CreateTrainerByStaffResult>(linkResult.Error);

        await _userRepository.AddAsync(user, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(new CreateTrainerByStaffResult(user.Id, firstPassword.Text));
    }

    private async Task<Result<CreateTrainerByStaffResult>> ReuseExistingAsync(
        DomainEntities.User existing, Error reservedForOtherRole, Guid gymId, CancellationToken ct)
    {
        if (existing.Role != UserRole.Trainer)
            return Result.Failure<CreateTrainerByStaffResult>(reservedForOtherRole);

        if (TrainerEnrolment.WorksAt(existing, gymId))
            return Result.Success(new CreateTrainerByStaffResult(existing.Id, await SayAgainAsync(existing, ct)));

        var linked = await _enrolment.LinkAsync(existing, gymId, ct);
        return linked.IsFailure
            ? Result.Failure<CreateTrainerByStaffResult>(linked.Error)
            : Result.Success(new CreateTrainerByStaffResult(existing.Id, InitialPassword: null));
    }

    /// <summary>
    /// The desk presses again because the first answer was lost: the account was made and nobody ever
    /// saw its password. Null for a coach who has been in, or was added long ago: theirs is their own.
    /// </summary>
    private async Task<string?> SayAgainAsync(DomainEntities.User coach, CancellationToken ct)
    {
        var account = await _userRepository.GetByIdWithRefreshTokensAsync(coach.Id, ct);
        if (account is null || !account.IsNewAndNeverUsed(DateTime.UtcNow))
            return null;

        var password = await _firstPasswords.ForNewAccountAsync(ct);
        account.UpdatePasswordHash(password.Hash);
        await _unitOfWork.SaveChangesAsync(ct);
        return password.Text;
    }
}
