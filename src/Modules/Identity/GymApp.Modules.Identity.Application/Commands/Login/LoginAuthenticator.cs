using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using DomainEntities = GymApp.Modules.Identity.Domain.Entities;

namespace GymApp.Modules.Identity.Application.Commands.Login;

/// <summary>
/// Finds the account for an email and password and decides whether it may sign in: the
/// credentials match, the account is not suspended or deleted, and a coach has not been removed
/// from their gym. Used by <see cref="LoginCommandHandler"/>.
/// </summary>
internal sealed class LoginAuthenticator
{
    private readonly IUserRepository _userRepository;
    private readonly IPasswordHasher _passwordHasher;
    private readonly RemovedCoachGate _removedCoachGate;
    private readonly ISignInTries _tries;

    public LoginAuthenticator(
        IUserRepository userRepository,
        IPasswordHasher passwordHasher,
        RemovedCoachGate removedCoachGate,
        ISignInTries tries)
    {
        _userRepository = userRepository;
        _passwordHasher = passwordHasher;
        _removedCoachGate = removedCoachGate;
        _tries = tries;
    }

    public async Task<Result<DomainEntities.User>> AuthenticateAsync(LoginCommand request, CancellationToken cancellationToken)
    {
        var emailResult = Email.Create(request.Email);
        if (emailResult.IsFailure)
            return Result.Failure<DomainEntities.User>(UserErrors.InvalidCredentials);

        var email = emailResult.Value;
        if (await _tries.BeginAsync(email.Value, cancellationToken) is { } wait)
            return Result.Failure<DomainEntities.User>(UserErrors.TooManyTries(wait));

        var user = await _userRepository.GetByEmailAsync(email, cancellationToken);
        if (user is null || !_passwordHasher.Verify(request.Password, user.PasswordHash))
        {
            await _tries.WrongAsync(email.Value, cancellationToken);
            return Result.Failure<DomainEntities.User>(UserErrors.InvalidCredentials);
        }

        await _tries.ForgetAsync(email.Value, cancellationToken);

        var account = EnsureAccountCanSignIn(user);
        if (account.IsFailure)
            return account;

        return await _removedCoachGate.CheckAsync(user, cancellationToken) is { } removed
            ? Result.Failure<DomainEntities.User>(removed)
            : account;
    }

    private static Result<DomainEntities.User> EnsureAccountCanSignIn(DomainEntities.User user) => user.Status switch
    {
        UserStatus.Suspended => Result.Failure<DomainEntities.User>(UserErrors.AccountSuspended),
        UserStatus.Deleted => Result.Failure<DomainEntities.User>(UserErrors.AccountDeleted),
        _ => Result.Success(user)
    };
}
