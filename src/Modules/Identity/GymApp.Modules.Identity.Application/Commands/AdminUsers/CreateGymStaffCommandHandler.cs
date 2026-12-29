using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using DomainEntities = GymApp.Modules.Identity.Domain.Entities;

namespace GymApp.Modules.Identity.Application.Commands.AdminUsers;

internal sealed class CreateGymStaffCommandHandler : ICommandHandler<CreateGymStaffCommand, CreateGymStaffResult>
{
    private readonly IUserRepository _userRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly IPasswordHasher _passwordHasher;
    private readonly FirstPasswordIssuer _firstPasswords;

    public CreateGymStaffCommandHandler(
        IUserRepository userRepository,
        IIdentityUnitOfWork unitOfWork,
        IPasswordHasher passwordHasher,
        FirstPasswordIssuer firstPasswords)
    {
        _userRepository = userRepository;
        _unitOfWork = unitOfWork;
        _passwordHasher = passwordHasher;
        _firstPasswords = firstPasswords;
    }

    public async Task<Result<CreateGymStaffResult>> Handle(CreateGymStaffCommand request, CancellationToken cancellationToken)
    {
        var emailResult = Email.Create(request.Email);
        if (emailResult.IsFailure)
            return Result.Failure<CreateGymStaffResult>(emailResult.Error);

        var existing = await _userRepository.GetByEmailAsync(emailResult.Value, cancellationToken);
        if (existing is not null)
            return await ReuseAsync(existing, request.GymId, cancellationToken);

        var password = await PasswordOfAsync(request, cancellationToken);
        var newUser = NewStaff(request, emailResult.Value, password);
        if (newUser.IsFailure)
            return Result.Failure<CreateGymStaffResult>(newUser.Error);

        await _userRepository.AddAsync(newUser.Value, cancellationToken);
        return await LinkAsync(newUser.Value, request.GymId, password.Told, cancellationToken);
    }

    /// <summary>Kept as <paramref name="Hash"/>; <paramref name="Told"/> only when it was made here.</summary>
    private sealed record StaffPassword(string Hash, string? Told)
    {
        public override string ToString() => nameof(StaffPassword);
    }

    private async Task<StaffPassword> PasswordOfAsync(CreateGymStaffCommand request, CancellationToken cancellationToken)
    {
        if (!string.IsNullOrWhiteSpace(request.Password))
            return new StaffPassword(_passwordHasher.Hash(request.Password), Told: null);

        var issued = await _firstPasswords.ForNewAccountAsync(cancellationToken);
        return new StaffPassword(issued.Hash, issued.Text);
    }

    private async Task<Result<CreateGymStaffResult>> LinkAsync(
        DomainEntities.User user, Guid gymId, string? initialPassword, CancellationToken cancellationToken)
    {
        var linkResult = user.LinkToGym(new() { GymId = gymId, Role = UserRole.GymStaff });
        if (linkResult.IsFailure)
            return Result.Failure<CreateGymStaffResult>(linkResult.Error);

        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(new CreateGymStaffResult(user.Id, initialPassword));
    }

    /// <summary>
    /// Only an account that is already staff, moving from another gym: an owner, admin, coach or
    /// member would lose their own identity to a staff role. Their password stays their own.
    /// </summary>
    private async Task<Result<CreateGymStaffResult>> ReuseAsync(
        DomainEntities.User existing, Guid gymId, CancellationToken cancellationToken)
    {
        if (existing.Role != UserRole.GymStaff)
            return Result.Failure<CreateGymStaffResult>(UserErrors.EmailReservedForOtherRole);

        if (existing.GymMemberships.Any(m => m.IsActiveAt(gymId)))
            return Result.Failure<CreateGymStaffResult>(UserErrors.AlreadyStaffHere);

        if (existing.GymMemberships.Any(m => m.IsActive))
            return Result.Failure<CreateGymStaffResult>(new Error("User.AlreadyHasActiveMembership", "This user already has an active gym membership. Each user may belong to one gym at a time."));

        return await LinkAsync(existing, gymId, initialPassword: null, cancellationToken);
    }

    private static Result<DomainEntities.User> NewStaff(CreateGymStaffCommand request, Email email, StaffPassword password)
    {
        var phoneResult = PhoneNumber.Create(MemberPhoneNormalizer.NormalizeOrPlaceholder(request.Phone, request.Email));
        if (phoneResult.IsFailure)
            return Result.Failure<DomainEntities.User>(phoneResult.Error);

        var user = DomainEntities.User.Create(
            new NewUserDetails
            {
                Email = email,
                PhoneNumber = phoneResult.Value,
                PasswordHash = password.Hash,
                PasswordGivenByOthers = true,
                FirstName = request.FirstName,
                LastName = request.LastName,
                Gender = Gender.Male
            },
            UserRole.GymStaff);

        user.Activate();
        return Result.Success(user);
    }
}
