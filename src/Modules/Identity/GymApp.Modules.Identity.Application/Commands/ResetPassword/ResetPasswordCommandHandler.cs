using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Modules.Identity.Application.Commands.ResetPassword;

internal sealed class ResetPasswordCommandHandler : ICommandHandler<ResetPasswordCommand>
{
    private readonly IUserRepository _userRepository;
    private readonly IOtpCodeRepository _otpCodeRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly IPasswordHasher _passwordHasher;
    private readonly ISignInTries _tries;

    public ResetPasswordCommandHandler(
        IUserRepository userRepository,
        IOtpCodeRepository otpCodeRepository,
        IIdentityUnitOfWork unitOfWork,
        IPasswordHasher passwordHasher,
        ISignInTries tries)
    {
        _userRepository = userRepository;
        _otpCodeRepository = otpCodeRepository;
        _unitOfWork = unitOfWork;
        _passwordHasher = passwordHasher;
        _tries = tries;
    }

    public async Task<Result> Handle(ResetPasswordCommand request, CancellationToken cancellationToken)
    {
        var emailResult = Email.Create(request.Email);
        if (emailResult.IsFailure)
            return Result.Failure(UserErrors.InvalidCredentials);

        var user = await _userRepository.GetByEmailAsync(emailResult.Value, cancellationToken);
        if (user is null)
            return Result.Failure(UserErrors.InvalidCredentials);

        var otpCode = await _otpCodeRepository.GetLatestAsync(user.Id, OtpPurpose.PasswordReset, cancellationToken);
        if (OtpCheck.Use(otpCode, request.Code) is { } error)
        {
            await _unitOfWork.SaveChangesAsync(cancellationToken);
            return Result.Failure(error);
        }

        // Nothing is saved, so the same code still works for another password.
        if (NewPasswordCheck.Refusal(request.NewPassword, user, _passwordHasher) is { } refusal)
            return Result.Failure(refusal);

        // Whoever knew the old password is signed out everywhere: that is often why it is reset.
        var signedIn = await _userRepository.GetByIdWithRefreshTokensAsync(user.Id, cancellationToken);
        signedIn?.RevokeAllRefreshTokens();

        var passwordHash = _passwordHasher.Hash(request.NewPassword);
        user.ChooseOwnPassword(passwordHash);

        await _unitOfWork.SaveChangesAsync(cancellationToken);

        await _tries.ForgetAsync(user.Email.Value, cancellationToken);

        return Result.Success();
    }
}
