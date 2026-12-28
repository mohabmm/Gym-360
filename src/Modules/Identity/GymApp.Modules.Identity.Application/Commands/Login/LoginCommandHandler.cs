using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Application.DTOs;
using DomainEntities = GymApp.Modules.Identity.Domain.Entities;

namespace GymApp.Modules.Identity.Application.Commands.Login;

internal sealed class LoginCommandHandler : ICommandHandler<LoginCommand, TokenResponse>
{
    private readonly LoginAuthenticator _authenticator;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly IJwtTokenService _jwtTokenService;
    private readonly LoginUserResponseBuilder _userResponseBuilder;

    public LoginCommandHandler(
        LoginAuthenticator authenticator,
        IIdentityUnitOfWork unitOfWork,
        IJwtTokenService jwtTokenService,
        LoginUserResponseBuilder userResponseBuilder)
    {
        _authenticator = authenticator;
        _unitOfWork = unitOfWork;
        _jwtTokenService = jwtTokenService;
        _userResponseBuilder = userResponseBuilder;
    }

    public async Task<Result<TokenResponse>> Handle(LoginCommand request, CancellationToken cancellationToken)
    {
        var userResult = await _authenticator.AuthenticateAsync(request, cancellationToken);
        if (userResult.IsFailure)
            return Result.Failure<TokenResponse>(userResult.Error);

        var user = userResult.Value;
        user.RecordLogin();
        // The only moment the typed text is seen: accounts from before the mark was kept.
        if (StaffCreatedAccount.IsShared(request.Password))
            user.AskForNewPassword();

        var accessToken = await _jwtTokenService.GenerateAccessTokenAsync(user, cancellationToken);
        var refreshTokenValue = await _jwtTokenService.GenerateRefreshTokenAsync(cancellationToken);
        var refreshTokenExpiry = _jwtTokenService.GetRefreshTokenExpiryTime();

        var refreshToken = DomainEntities.RefreshToken.Create(refreshTokenValue, refreshTokenExpiry);
        user.AddRefreshToken(refreshToken);

        await _unitOfWork.SaveChangesAsync(cancellationToken);

        var userResponse = await _userResponseBuilder.BuildAsync(user, cancellationToken);

        return Result.Success(new TokenResponse(
            accessToken,
            refreshTokenValue,
            _jwtTokenService.GetAccessTokenExpiryTime(),
            userResponse));
    }
}
