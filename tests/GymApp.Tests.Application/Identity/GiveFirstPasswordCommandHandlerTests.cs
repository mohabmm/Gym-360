using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.GiveFirstPassword;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Events;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Tests.Application.Identity;

/// <summary>The first password got lost, or the person came from an old list: the desk gives them a new one.</summary>
public class GiveFirstPasswordCommandHandlerTests
{
    private const string MadeUpEmail = "imported-0007-abc@gymapp.local";

    private static readonly Guid GymId = Guid.NewGuid();
    private static readonly Guid Receptionist = Guid.NewGuid();

    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IPasswordHasher _hasher = Substitute.For<IPasswordHasher>();
    private FirstPasswordPolicy _switches = FirstPasswordSwitches.Policy();

    public GiveFirstPasswordCommandHandlerTests() =>
        _hasher.Hash(Arg.Any<string>()).Returns(ci => $"hashed:{ci.Arg<string>()}");

    private User Person(UserRole role = UserRole.Trainee, string email = "mona@example.com", Guid? gym = null)
    {
        var user = User.Create(
            new NewUserDetails
            {
                Email = Email.Create(email).Value,
                PhoneNumber = PhoneNumber.Create("+201001596189").Value,
                PasswordHash = "old-hash",
                FirstName = "Mona",
                LastName = "Adel",
                Gender = Gender.Female
            },
            role);
        user.Activate();
        user.LinkToGym(gym ?? GymId, role, section: null, memberNumber: "0007");
        user.AddRefreshToken(RefreshToken.Create("phone", DateTime.UtcNow.AddDays(30)));
        user.ClearDomainEvents();
        _users.GetByIdWithRefreshTokensAsync(user.Id, Arg.Any<CancellationToken>()).Returns(user);
        return user;
    }

    private Task<Result<GivenFirstPassword>> GiveAsync(User person, string? email = null) =>
        new GiveFirstPasswordCommandHandler(_users, _unitOfWork, new FirstPasswordIssuer(_switches, _hasher))
            .Handle(new GiveFirstPasswordCommand(GymId, person.Id, Receptionist, email), CancellationToken.None);

    private async Task RefusedAsync(User person, Error reason, string? email = null)
    {
        (await GiveAsync(person, email)).Error.Should().Be(reason);
        person.PasswordHash.Should().Be("old-hash");
        person.RefreshTokens.Should().OnlyContain(t => t.IsActive);
        await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData(UserRole.Trainee)]
    [InlineData(UserRole.Trainer)]
    public async Task The_new_password_replaces_the_old_one_and_signs_their_phones_out(UserRole role)
    {
        var person = Person(role);

        var given = (await GiveAsync(person)).Value;

        given.Email.Should().Be("mona@example.com");
        person.PasswordHash.Should().Be($"hashed:{given.InitialPassword}");
        person.RefreshTokens.Should().OnlyContain(t => !t.IsActive);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task It_is_the_shared_one_again_while_everybody_starts_with_it()
    {
        var person = Person();

        (await GiveAsync(person)).Value.InitialPassword.Should().Be(StaffCreatedAccount.DefaultPassword);

        person.OnFirstPassword.Should().BeTrue("they are asked for a new one when they sign in with it");
    }

    [Fact]
    public async Task It_is_one_of_their_own_each_time_once_that_is_switched_on()
    {
        var person = Person();
        _switches = FirstPasswordSwitches.OwnForEach;

        var given = new[] { (await GiveAsync(person)).Value.InitialPassword, (await GiveAsync(person)).Value.InitialPassword };

        given.Should().OnlyHaveUniqueItems().And.NotContain(StaffCreatedAccount.DefaultPassword);
        person.OnFirstPassword.Should().BeTrue();
    }

    [Fact]
    public async Task Who_gave_it_is_written_down_and_the_password_is_not()
    {
        var person = Person();

        await GiveAsync(person);

        person.GetDomainEvents().Should().Equal(new FirstPasswordGivenDomainEvent(person.Id, GymId, Receptionist));
    }

    [Fact]
    public async Task Someone_from_another_gym_or_nobody_at_all_is_not_found()
    {
        var elsewhere = Person(gym: Guid.NewGuid());
        await RefusedAsync(elsewhere, UserErrors.NotFound(elsewhere.Id));

        var removed = Person();
        removed.LeaveGym(GymId, UserRole.Trainee);
        await RefusedAsync(removed, UserErrors.NotFound(removed.Id));

        var unknown = Guid.NewGuid();
        (await new GiveFirstPasswordCommandHandler(_users, _unitOfWork, new FirstPasswordIssuer(_switches, _hasher))
            .Handle(new GiveFirstPasswordCommand(GymId, unknown, Receptionist, null), default)).Error.Should().Be(UserErrors.NotFound(unknown));
    }

    // Reception must not be able to take the manager's or the owner's account.
    [Theory]
    [InlineData(UserRole.GymStaff)]
    [InlineData(UserRole.GymOwner)]
    [InlineData(UserRole.PlatformAdmin)]
    public async Task Only_members_and_coaches_get_one(UserRole role)
    {
        var person = Person(role);
        await RefusedAsync(person, UserErrors.NotFound(person.Id));
    }

    [Fact]
    public async Task A_suspended_account_stays_suspended_and_keeps_its_password()
    {
        var person = Person();
        person.Suspend();
        await RefusedAsync(person, UserErrors.AccountSuspended);
    }

    // They deleted their account: the desk must not open it again.
    [Fact]
    public async Task A_deleted_account_stays_closed()
    {
        var person = Person();
        person.MarkDeleted();
        await RefusedAsync(person, UserErrors.NotFound(person.Id));
    }

    // Brought in from an old list with no email: a password alone would not let them in.
    [Fact]
    public async Task A_member_with_no_email_needs_one_first_then_signs_in_with_it()
    {
        var person = Person(email: MadeUpEmail);
        await RefusedAsync(person, UserErrors.SignInEmailMissing);
        await RefusedAsync(person, UserErrors.InvalidEmail, "mona");

        var given = (await GiveAsync(person, " Mona@Example.com ")).Value;

        given.Email.Should().Be("mona@example.com");
        person.Email.Value.Should().Be("mona@example.com");
    }

    [Fact]
    public async Task An_email_someone_else_signs_in_with_is_refused()
    {
        var person = Person(email: MadeUpEmail);
        _users.ExistsAsync(Email.Create("taken@example.com").Value, Arg.Any<CancellationToken>()).Returns(true);

        await RefusedAsync(person, UserErrors.EmailAlreadyExists, "taken@example.com");
        person.Email.Value.Should().Be(MadeUpEmail);
    }

    // The desk may add a missing email here, never move an account to another address.
    [Fact]
    public async Task A_real_email_is_never_replaced()
    {
        var person = Person();

        (await GiveAsync(person, "other@example.com")).Value.Email.Should().Be("mona@example.com");

        person.Email.Value.Should().Be("mona@example.com");
    }
}
