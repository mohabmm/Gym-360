using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Modules.Identity.Application.Commands.GiveFirstPassword;

/// <summary>
/// The way out when a first password was lost, and how members brought in from an old list get
/// theirs: the desk gives a new one. The old password and every phone signed in with it stop working.
/// </summary>
internal sealed class GiveFirstPasswordCommandHandler : ICommandHandler<GiveFirstPasswordCommand, GivenFirstPassword>
{
    private readonly IUserRepository _userRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly IPasswordHasher _passwordHasher;

    public GiveFirstPasswordCommandHandler(
        IUserRepository userRepository,
        IIdentityUnitOfWork unitOfWork,
        IPasswordHasher passwordHasher)
    {
        _userRepository = userRepository;
        _unitOfWork = unitOfWork;
        _passwordHasher = passwordHasher;
    }

    public async Task<Result<GivenFirstPassword>> Handle(GiveFirstPasswordCommand request, CancellationToken cancellationToken)
    {
        var user = await _userRepository.GetByIdWithRefreshTokensAsync(request.UserId, cancellationToken);
        if (user is null || !IsMemberOrCoachOf(user, request.GymId))
            return Result.Failure<GivenFirstPassword>(UserErrors.NotFound(request.UserId));

        if (user.Status == UserStatus.Suspended)
            return Result.Failure<GivenFirstPassword>(UserErrors.AccountSuspended);

        var canSignIn = await EnsureSignInEmailAsync(user, request.Email, cancellationToken);
        if (canSignIn.IsFailure)
            return Result.Failure<GivenFirstPassword>(canSignIn.Error);

        var password = FirstPassword.New();
        user.GiveFirstPassword(_passwordHasher.Hash(password), request.GymId, request.GivenBy);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(new GivenFirstPassword(user.Email.Value, password));
    }

    // Not the gym's staff or its owner: whoever is at the desk could take over their account.
    private static bool IsMemberOrCoachOf(User user, Guid gymId) =>
        user is { Status: not UserStatus.Deleted, Role: UserRole.Trainee or UserRole.Trainer }
        && user.GymMemberships.Any(m => m.IsActiveAs(gymId, user.Role));

    private async Task<Result> EnsureSignInEmailAsync(User user, string? typed, CancellationToken cancellationToken)
    {
        if (!user.Email.IsMadeUp)
            return Result.Success();

        if (string.IsNullOrWhiteSpace(typed))
            return Result.Failure(UserErrors.SignInEmailMissing);

        var email = Email.Create(typed.Trim());
        if (email.IsFailure)
            return Result.Failure(email.Error);

        if (await _userRepository.ExistsAsync(email.Value, cancellationToken))
            return Result.Failure(UserErrors.EmailAlreadyExists);

        user.SetSignInEmail(email.Value);
        return Result.Success();
    }
}
