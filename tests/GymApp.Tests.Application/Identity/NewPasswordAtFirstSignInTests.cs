using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.ChangePassword;
using GymApp.Modules.Identity.Application.Commands.Login;
using GymApp.Modules.Identity.Application.Commands.RefreshToken;
using GymApp.Modules.Identity.Application.Commands.ResetPassword;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Application.DTOs;
using GymApp.Modules.Identity.Application.Queries.GetCurrentUser;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Tests.Application.Identity;

/// <summary>
/// Somebody else chose their password (reception, the owner), or they still use the shared first
/// one: the apps are told to ask for a new one, and whether they may skip it for now.
/// </summary>
public class NewPasswordAtFirstSignInTests
{
    private const string Own = "Their-own-1";
    private const string Chosen = "Chosen-now-2";
    private const string Code = "482913";

    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IOtpCodeRepository _codes = Substitute.For<IOtpCodeRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IPasswordHasher _hasher = Substitute.For<IPasswordHasher>();
    private readonly IJwtTokenService _jwt = Substitute.For<IJwtTokenService>();
    private readonly IGymRegistry _registry = Substitute.For<IGymRegistry>();
    private readonly RemovedCoachGate _gate = new(Substitute.For<ICoachGymStanding>());

    public NewPasswordAtFirstSignInTests()
    {
        _hasher.Hash(Arg.Any<string>()).Returns(ci => $"hashed:{ci.Arg<string>()}");
        _hasher.Verify(Arg.Any<string>(), Arg.Any<string>()).Returns(ci => ci.ArgAt<string>(1) == $"hashed:{ci.ArgAt<string>(0)}");
        _jwt.GenerateRefreshTokenAsync(Arg.Any<CancellationToken>()).Returns("rt-new");
        _jwt.GetRefreshTokenExpiryTime().Returns(DateTime.UtcNow.AddDays(30));
    }

    private User Person(string password, bool givenByOthers = false, UserRole role = UserRole.Trainee)
    {
        var user = User.Create(
            new NewUserDetails
            {
                Email = Email.Create("mona@example.com").Value,
                PhoneNumber = PhoneNumber.Create("+201000000123").Value,
                PasswordHash = $"hashed:{password}",
                PasswordGivenByOthers = givenByOthers,
                FirstName = "Mona",
                LastName = "Adel",
                Gender = Gender.Female
            },
            role);
        user.Activate();
        user.AddRefreshToken(RefreshToken.Create("rt-old", DateTime.UtcNow.AddDays(30)));
        _users.GetByEmailAsync(user.Email, Arg.Any<CancellationToken>()).Returns(user);
        _users.GetByIdAsync(user.Id, Arg.Any<CancellationToken>()).Returns(user);
        _users.GetByIdWithRefreshTokensAsync(user.Id, Arg.Any<CancellationToken>()).Returns(user);
        _users.GetByRefreshTokenAsync("rt-old", Arg.Any<CancellationToken>()).Returns(user);
        return user;
    }

    private static FirstPasswordPolicy Policy(params (string Key, string Value)[] saved) => FirstPasswordSwitches.Policy(saved);

    private async Task<UserResponse> SignInAsync(User user, string password, FirstPasswordPolicy? policy = null) =>
        (await new LoginCommandHandler(new LoginAuthenticator(_users, _hasher, _gate, Substitute.For<ISignInTries>()), _unitOfWork, _jwt, Me(policy))
            .Handle(new LoginCommand(user.Email.Value, password), default)).Value.User;

    private LoginUserResponseBuilder Me(FirstPasswordPolicy? policy) =>
        new(Substitute.For<IGymLookupService>(), _registry, policy ?? Policy());

    private async Task<UserResponse> OpenAgainAsync(FirstPasswordPolicy? policy = null) =>
        (await new RefreshTokenCommandHandler(_users, _unitOfWork, _jwt, new SessionUserResponses(_registry, policy ?? Policy()), _gate)
            .Handle(new RefreshTokenCommand("rt-old"), default)).Value.User;

    private Task<Result> ChangeAsync(User user, string current, string next) =>
        new ChangePasswordCommandHandler(_users, _unitOfWork, _hasher)
            .Handle(new ChangePasswordCommand(user.Id, current, next) { KeepSession = "rt-old" }, default);

    private Task<Result> ResetAsync(User user, string next) =>
        new ResetPasswordCommandHandler(_users, _codes, _unitOfWork, _hasher, Substitute.For<ISignInTries>())
            .Handle(new ResetPasswordCommand(user.Email.Value, Code, next), default);

    [Fact]
    public async Task Someone_whose_password_reception_chose_is_asked_for_a_new_one_at_sign_in_and_every_time_the_app_opens()
    {
        var person = Person("Reception-1", givenByOthers: true);

        (await SignInAsync(person, "Reception-1")).OnFirstPassword.Should().BeTrue();
        (await OpenAgainAsync()).OnFirstPassword.Should().BeTrue();
        (await new GetCurrentUserQueryHandler(_users, Me(null)).Handle(new GetCurrentUserQuery(person.Id), default))
            .Value.OnFirstPassword.Should().BeTrue();
    }

    [Fact]
    public async Task Someone_added_long_ago_who_still_uses_the_shared_one_is_asked_too_from_then_on()
    {
        var person = Person(StaffCreatedAccount.DefaultPassword);
        (await OpenAgainAsync()).OnFirstPassword.Should().BeFalse("nobody knows until they type it");

        (await SignInAsync(person, StaffCreatedAccount.DefaultPassword)).OnFirstPassword.Should().BeTrue();

        person.OnFirstPassword.Should().BeTrue();
        await _unitOfWork.Received().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Someone_with_a_password_of_their_own_is_asked_nothing()
    {
        var response = await SignInAsync(Person(Own), Own);

        (response.OnFirstPassword, response.CanSkipNewPassword).Should().Be((false, false));
    }

    // The gym the owner opens, and a phone opened again on that gym, answer the same.
    [Fact]
    public async Task An_owner_the_super_admin_added_is_asked_in_the_gym_they_open_too()
    {
        var owner = Person("Admin-chose-1", givenByOthers: true, UserRole.GymOwner);

        var response = await new SessionUserResponses(_registry, Policy())
            .InGymAsync(owner, new GymRegistration { GymId = Guid.NewGuid(), Name = "Maadi" }, default);

        (response.GymName, response.OnFirstPassword, response.CanSkipNewPassword).Should().Be(("Maadi", true, true));
    }

    [Theory]
    [InlineData(null, true)]
    [InlineData("true", true)]
    [InlineData("false", false)]
    public async Task It_can_be_skipped_until_the_super_admin_switches_that_off(string? saved, bool canSkip)
    {
        var policy = saved is null ? Policy() : Policy((FirstPasswordSettings.CanSkipKey, saved));
        var person = Person("Reception-1", givenByOthers: true);

        (await SignInAsync(person, "Reception-1", policy)).CanSkipNewPassword.Should().Be(canSkip);
        (await OpenAgainAsync(policy)).CanSkipNewPassword.Should().Be(canSkip);
    }

    [Fact]
    public async Task Once_they_choose_their_own_they_are_not_asked_again()
    {
        var person = Person("Reception-1", givenByOthers: true);

        (await ChangeAsync(person, "Reception-1", Chosen)).IsSuccess.Should().BeTrue();

        (await SignInAsync(person, Chosen)).OnFirstPassword.Should().BeFalse();
        (await OpenAgainAsync()).OnFirstPassword.Should().BeFalse();
    }

    [Fact]
    public async Task A_new_one_by_an_emailed_code_counts_as_their_own()
    {
        var person = Person("Reception-1", givenByOthers: true);
        CodeSentTo(person);

        (await ResetAsync(person, Chosen)).IsSuccess.Should().BeTrue();

        person.OnFirstPassword.Should().BeFalse();
    }

    // One test, not a theory: a theory's values are printed, and the shared one must not be.
    [Fact]
    public async Task The_one_they_were_given_and_the_shared_one_are_refused_and_nothing_changes()
    {
        foreach (var (next, code) in new[] { ("Reception-1", "User.PasswordNotChanged"), (StaffCreatedAccount.DefaultPassword, "User.PasswordIsTheSharedOne") })
        {
            var person = Person("Reception-1", givenByOthers: true);
            CodeSentTo(person);

            (await ChangeAsync(person, "Reception-1", next)).Error.Code.Should().Be(code);
            (await ResetAsync(person, next)).Error.Code.Should().Be(code);

            person.OnFirstPassword.Should().BeTrue();
            person.RefreshTokens.Should().OnlyContain(t => t.IsActive);
            await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
        }
    }

    private void CodeSentTo(User person)
    {
        var code = OtpCode.Create(person.Id, Code, OtpPurpose.PasswordReset, TimeSpan.FromMinutes(10));
        _codes.GetLatestAsync(person.Id, OtpPurpose.PasswordReset, Arg.Any<CancellationToken>()).Returns(code);
    }
}
