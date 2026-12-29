using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.Login;
using GymApp.Modules.Identity.Application.Commands.RefreshToken;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Application.DTOs;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using DomainRefreshToken = GymApp.Modules.Identity.Domain.Entities.RefreshToken;

namespace GymApp.Tests.Application.Identity;

/// <summary>
/// A coach a gym has removed can no longer sign in or refresh their token. Before, removing a
/// coach changed only the gym's data, and sign-in kept issuing tokens for that gym. Coaches
/// waiting for approval, coaches of other gyms and every other role sign in as before.
/// </summary>
public sealed class RemovedCoachSignInTests
{
    private const string Password = "S3cret!pass";

    private readonly Guid _gymA = Guid.NewGuid();
    private readonly Guid _gymB = Guid.NewGuid();

    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IPasswordHasher _hasher = Substitute.For<IPasswordHasher>();
    private readonly IJwtTokenService _jwt = Substitute.For<IJwtTokenService>();
    private readonly IGymRegistry _registry = Substitute.For<IGymRegistry>();
    private readonly IGymLookupService _gymLookup = Substitute.For<IGymLookupService>();
    private readonly ICoachGymStanding _standing = Substitute.For<ICoachGymStanding>();

    public RemovedCoachSignInTests()
    {
        _hasher.Verify(Password, "hashed").Returns(true);
        _jwt.GenerateAccessTokenAsync(Arg.Any<User>(), Arg.Any<CancellationToken>()).Returns("access");
        _jwt.GenerateRefreshTokenAsync(Arg.Any<CancellationToken>()).Returns("rt-new");
        _jwt.GetRefreshTokenExpiryTime().Returns(DateTime.UtcNow.AddDays(30));
    }

    // --- Fixtures -----------------------------------------------------------------

    private User NewUser(UserRole role)
    {
        var user = User.Create(new NewUserDetails
        {
            Email = Email.Create($"{Guid.NewGuid():N}@example.com").Value,
            PhoneNumber = PhoneNumber.Create("+201234567890").Value,
            PasswordHash = "hashed",
            FirstName = "Karim",
            LastName = "Hassan",
            Gender = Gender.Male,
        }, role);
        user.Activate();
        _users.GetByEmailAsync(user.Email, Arg.Any<CancellationToken>()).Returns(user);
        return user;
    }

    private User CoachOf(Guid gymId)
    {
        var coach = NewUser(UserRole.Trainer);
        coach.LinkToGym(new() { GymId = gymId, Role = UserRole.Trainer }).IsSuccess.Should().BeTrue();
        return coach;
    }

    // A coach who left gym A (membership switched off) and now works at gym B.
    private User CoachMovedFromAToB()
    {
        var coach = CoachOf(_gymA);
        coach.GymMemberships.Single().Deactivate();
        coach.LinkToGym(new() { GymId = _gymB, Role = UserRole.Trainer }).IsSuccess.Should().BeTrue();
        return coach;
    }

    private void GymRemoved(Guid gymId, User coach) =>
        _standing.IsRemovedFromGymAsync(gymId, coach.Id, Arg.Any<CancellationToken>()).Returns(true);

    private void EveryGymSaysRemoved() =>
        _standing.IsRemovedFromGymAsync(Arg.Any<Guid>(), Arg.Any<Guid>(), Arg.Any<CancellationToken>()).Returns(true);

    private RemovedCoachGate Gate() => new(_standing);

    private Task<GymApp.Common.Domain.Result<TokenResponse>> SignIn(User user, string password = Password) =>
        new LoginCommandHandler(
                new LoginAuthenticator(_users, _hasher, Gate(), Substitute.For<ISignInTries>()),
                _unitOfWork,
                _jwt,
                new LoginUserResponseBuilder(_gymLookup, _registry, FirstPasswordSwitches.Policy()))
            .Handle(new LoginCommand(user.Email.Value, password), CancellationToken.None);

    private Task<GymApp.Common.Domain.Result<TokenResponse>> Refresh(User user)
    {
        user.AddRefreshToken(DomainRefreshToken.Create("rt-old", DateTime.UtcNow.AddDays(1)));
        _users.GetByRefreshTokenAsync("rt-old", Arg.Any<CancellationToken>()).Returns(user);
        return new RefreshTokenCommandHandler(_users, _unitOfWork, _jwt, new SessionUserResponses(_registry, FirstPasswordSwitches.Policy()), Gate())
            .Handle(new RefreshTokenCommand("rt-old"), CancellationToken.None);
    }

    private Task DidNotAskAnyGym() =>
        _standing.DidNotReceiveWithAnyArgs().IsRemovedFromGymAsync(default, default, default);

    // --- Removed coach: refused -----------------------------------------------------

    [Fact]
    public async Task Removed_coach_cannot_sign_in()
    {
        var coach = CoachOf(_gymA);
        GymRemoved(_gymA, coach);

        var result = await SignIn(coach);

        result.IsFailure.Should().BeTrue();
        result.Error.Should().Be(UserErrors.RemovedFromGym);
        coach.RefreshTokens.Should().BeEmpty();
        await _jwt.DidNotReceiveWithAnyArgs().GenerateAccessTokenAsync(default!, default);
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task Removed_coach_cannot_refresh_and_the_token_is_not_rotated()
    {
        var coach = CoachOf(_gymA);
        GymRemoved(_gymA, coach);

        var result = await Refresh(coach);

        result.IsFailure.Should().BeTrue();
        result.Error.Should().Be(UserErrors.RemovedFromGym);
        coach.RefreshTokens.Should().ContainSingle().Which.IsRevoked.Should().BeFalse();
        await _jwt.DidNotReceiveWithAnyArgs().GenerateAccessTokenAsync(default!, default);
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task Coach_whose_only_membership_was_switched_off_and_removed_cannot_sign_in()
    {
        var coach = CoachOf(_gymA);
        coach.GymMemberships.Single().Deactivate();
        GymRemoved(_gymA, coach);

        (await SignIn(coach)).Error.Should().Be(UserErrors.RemovedFromGym);
    }

    [Fact]
    public async Task Wrong_password_never_reveals_that_the_coach_was_removed()
    {
        var coach = CoachOf(_gymA);
        GymRemoved(_gymA, coach);

        var result = await SignIn(coach, password: "wrong");

        result.Error.Should().Be(UserErrors.InvalidCredentials);
        await DidNotAskAnyGym();
    }

    [Fact]
    public async Task Suspended_account_is_still_answered_as_suspended()
    {
        var coach = CoachOf(_gymA);
        coach.Suspend();
        GymRemoved(_gymA, coach);

        (await SignIn(coach)).Error.Should().Be(UserErrors.AccountSuspended);
        (await Refresh(coach)).Error.Should().Be(UserErrors.AccountSuspended);
    }

    // --- Everyone else: as before -----------------------------------------------------

    [Fact]
    public async Task Coach_of_a_gym_that_did_not_remove_them_signs_in_and_refreshes()
    {
        var coach = CoachOf(_gymA);

        var signIn = await SignIn(coach);
        var refresh = await Refresh(coach);

        signIn.IsSuccess.Should().BeTrue();
        signIn.Value.AccessToken.Should().Be("access");
        signIn.Value.User.GymId.Should().Be(_gymA);
        await _unitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>()); // once each
        refresh.IsSuccess.Should().BeTrue();
        refresh.Value.RefreshToken.Should().Be("rt-new");
        refresh.Value.User.GymId.Should().Be(_gymA);
    }

    [Fact]
    public async Task Coach_with_no_gym_yet_signs_in_without_any_gym_being_asked()
    {
        // Just registered, waiting for a gym to add or approve them.
        var coach = NewUser(UserRole.Trainer);
        EveryGymSaysRemoved();

        var result = await SignIn(coach);

        result.IsSuccess.Should().BeTrue();
        result.Value.User.GymId.Should().BeNull();
        await DidNotAskAnyGym();
    }

    [Fact]
    public async Task Coach_waiting_for_approval_signs_in_and_refreshes()
    {
        // How the demo seed stores a pending coach: a membership that is not active yet, and a
        // join request the gym has not decided (so the gym does not report them as removed).
        var coach = CoachOf(_gymA);
        coach.GymMemberships.Single().Deactivate();

        var signIn = await SignIn(coach);
        var refresh = await Refresh(coach);

        signIn.IsSuccess.Should().BeTrue();
        signIn.Value.User.GymId.Should().BeNull();
        refresh.IsSuccess.Should().BeTrue();
    }

    [Fact]
    public async Task Coach_removed_from_an_old_gym_keeps_the_gym_they_work_at_now()
    {
        var coach = CoachMovedFromAToB();
        GymRemoved(_gymA, coach);

        var signIn = await SignIn(coach);
        var refresh = await Refresh(coach);

        signIn.IsSuccess.Should().BeTrue();
        signIn.Value.User.GymId.Should().Be(_gymB, "the removed gym is never the one signed in to");
        refresh.IsSuccess.Should().BeTrue();
        refresh.Value.User.GymId.Should().Be(_gymB);
        // Only the gym the token is for is asked; the old gym plays no part.
        await _standing.DidNotReceive().IsRemovedFromGymAsync(_gymA, coach.Id, Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Coach_removed_from_the_gym_they_work_at_now_is_refused_even_with_an_old_gym()
    {
        var coach = CoachMovedFromAToB();
        GymRemoved(_gymB, coach);

        (await SignIn(coach)).Error.Should().Be(UserErrors.RemovedFromGym);
        (await Refresh(coach)).Error.Should().Be(UserErrors.RemovedFromGym);
    }

    [Theory]
    [InlineData(UserRole.GymStaff)]
    [InlineData(UserRole.Trainee)]
    [InlineData(UserRole.GymOwner)]
    [InlineData(UserRole.PlatformAdmin)]
    public async Task Other_roles_are_never_checked(UserRole role)
    {
        var user = NewUser(role);
        user.LinkToGym(new() { GymId = _gymA, Role = role, MemberNumber = role == UserRole.Trainee ? "0001" : null });
        EveryGymSaysRemoved();

        var signIn = await SignIn(user);
        var refresh = await Refresh(user);

        signIn.IsSuccess.Should().BeTrue();
        refresh.IsSuccess.Should().BeTrue();
        await DidNotAskAnyGym();
    }
}
