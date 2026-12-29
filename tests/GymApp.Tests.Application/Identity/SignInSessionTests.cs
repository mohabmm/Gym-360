using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.Login;
using GymApp.Modules.Identity.Application.Commands.RefreshToken;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Application.DTOs;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using DomainRefreshToken = GymApp.Modules.Identity.Domain.Entities.RefreshToken;

namespace GymApp.Tests.Application.Identity;

/// <summary>
/// Staying signed in: the app swaps its refresh token for a new one. A token that ran out, was
/// used before, or belongs to a closed account opens nothing.
/// </summary>
public class SignInSessionTests
{
    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IJwtTokenService _jwt = Substitute.For<IJwtTokenService>();
    private readonly IGymRegistry _registry = Substitute.For<IGymRegistry>();
    private readonly RemovedCoachGate _gate = new(Substitute.For<ICoachGymStanding>());
    private readonly DateTime _inThirtyDays = DateTime.UtcNow.AddDays(30);

    public SignInSessionTests()
    {
        _jwt.GenerateAccessTokenAsync(Arg.Any<User>(), Arg.Any<CancellationToken>()).Returns("access");
        _jwt.GenerateRefreshTokenAsync(Arg.Any<CancellationToken>()).Returns("rt-new");
        _jwt.GetRefreshTokenExpiryTime().Returns(_inThirtyDays);
    }

    private async Task<string> RefreshAsync(User user, string token)
    {
        _users.GetByRefreshTokenAsync(token, Arg.Any<CancellationToken>()).Returns(user);
        var result = await new RefreshTokenCommandHandler(_users, _unitOfWork, _jwt, new SessionUserResponses(_registry, FirstPasswordSwitches.Policy()), _gate)
            .Handle(new RefreshTokenCommand(token), CancellationToken.None);
        return result.IsSuccess ? result.Value.RefreshToken : result.Error.Code;
    }

    private static User MemberWithToken(string token, int validForDays)
    {
        var user = AdminUserManagementTestData.NewUser();
        user.AddRefreshToken(DomainRefreshToken.Create(token, DateTime.UtcNow.AddDays(validForDays)));
        return user;
    }

    [Fact]
    public async Task A_valid_token_is_swapped_for_a_new_one_and_works_only_once()
    {
        var member = MemberWithToken("rt-1", validForDays: 1);

        (await RefreshAsync(member, "rt-1")).Should().Be("rt-new");
        (await RefreshAsync(member, "rt-1")).Should().Be("User.RefreshTokenRevoked");

        member.RefreshTokens.Single(t => t.Token == "rt-new").ExpiresAt.Should().Be(_inThirtyDays);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_token_that_ran_out_asks_the_member_to_sign_in_again()
    {
        (await RefreshAsync(MemberWithToken("rt-old", validForDays: -1), "rt-old")).Should().Be("User.RefreshTokenExpired");

        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task A_deleted_account_is_not_kept_signed_in()
    {
        var member = MemberWithToken("rt-1", validForDays: 1);
        member.MarkDeleted();

        (await RefreshAsync(member, "rt-1")).Should().Be("User.AccountDeleted");
    }

    private async Task<Result<TokenResponse>> SignInAsync(User user)
    {
        var hasher = Substitute.For<IPasswordHasher>();
        hasher.Verify("pass", "hashed").Returns(true);
        _users.GetByEmailAsync(user.Email, Arg.Any<CancellationToken>()).Returns(user);
        return await new LoginCommandHandler(
                new LoginAuthenticator(_users, hasher, _gate, Substitute.For<ISignInTries>()), _unitOfWork, _jwt,
                new LoginUserResponseBuilder(Substitute.For<IGymLookupService>(), _registry, FirstPasswordSwitches.Policy()))
            .Handle(new LoginCommand(user.Email.Value, "pass"), CancellationToken.None);
    }

    [Fact]
    public async Task Signing_in_saves_the_token_the_app_was_given()
    {
        var member = AdminUserManagementTestData.NewUser();

        (await SignInAsync(member)).Value.RefreshToken.Should().Be("rt-new");

        member.RefreshTokens.Should().Contain(t => t.Token == "rt-new" && t.ExpiresAt == _inThirtyDays);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // An owner's gyms may be registered under their user id or their owner record; both show, once each.
    [Fact]
    public async Task An_owner_signs_in_to_a_choice_of_all_their_gyms()
    {
        var owner = AdminUserManagementTestData.NewUser(UserRole.GymOwner);
        owner.LinkToOwner(Guid.NewGuid());
        var (maadi, zayed) = (new GymRegistration { GymId = Guid.NewGuid(), Name = "Maadi" }, new GymRegistration { GymId = Guid.NewGuid(), Name = "Zayed" });
        _registry.GetByOwnerAsync(owner.OwnerId!.Value, Arg.Any<CancellationToken>()).Returns(new[] { maadi });
        _registry.GetByOwnerAsync(owner.Id, Arg.Any<CancellationToken>()).Returns(new[] { maadi, zayed });

        var user = (await SignInAsync(owner)).Value.User;

        user.OwnedGyms!.Select(g => g.Name).Should().Equal("Maadi", "Zayed");
        (user.GymId, user.PrincipalType).Should().Be((null, "Owner"));
    }
}
