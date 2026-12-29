using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Modules.Identity.Application.Commands.GiveFirstPassword;

/// <summary>
/// The way out when a password was lost, and how members brought in from an old list get their
/// first one: somebody above them gives a new one (<see cref="PasswordReach"/>). The old password
/// and every phone signed in with it stop working.
/// </summary>
internal sealed class GiveFirstPasswordCommandHandler : ICommandHandler<GiveFirstPasswordCommand, GivenFirstPassword>
{
    private readonly IUserRepository _userRepository;
    private readonly PasswordReach _reach;
    private readonly FirstPasswordHandOver _handOver;

    public GiveFirstPasswordCommandHandler(IUserRepository userRepository, PasswordReach reach, FirstPasswordHandOver handOver)
    {
        _userRepository = userRepository;
        _reach = reach;
        _handOver = handOver;
    }

    public async Task<Result<GivenFirstPassword>> Handle(GiveFirstPasswordCommand request, CancellationToken cancellationToken)
    {
        var user = await _userRepository.GetByIdWithRefreshTokensAsync(request.UserId, cancellationToken);
        if (user is { Status: UserStatus.Deleted } && user.GymMemberships.Any(m => m.GymId == request.By.GymId))
            return Result.Failure<GivenFirstPassword>(UserErrors.AccountDeleted);

        if (user is null || !await _reach.CoversAsync(request.By, user, cancellationToken))
            return Result.Failure<GivenFirstPassword>(UserErrors.NotFound(request.UserId));

        if (user.Status == UserStatus.Suspended)
            return Result.Failure<GivenFirstPassword>(UserErrors.AccountSuspended);

        var canSignIn = await EnsureSignInEmailAsync(user, request.Email, cancellationToken);
        return canSignIn.IsFailure
            ? Result.Failure<GivenFirstPassword>(canSignIn.Error)
            : Result.Success(await _handOver.GiveAsync(user, request.By, cancellationToken));
    }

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
