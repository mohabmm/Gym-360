using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Shared;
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
using GymApp.Modules.Identity.IntegrationEvents;

namespace GymApp.Tests.Application.Identity;

/// <summary>A password got lost, or the person came from an old list: somebody above them gives a new one.</summary>
public class GiveFirstPasswordCommandHandlerTests
{
    private const string MadeUpEmail = "imported-0007-abc@gymapp.local";

    private static readonly Guid GymId = Guid.NewGuid();
    private static readonly Guid Giver = Guid.NewGuid();

    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IPasswordHasher _hasher = Substitute.For<IPasswordHasher>();
    private readonly IStaffSubRoleResolver _jobs = Substitute.For<IStaffSubRoleResolver>();
    private readonly List<IIntegrationEvent> _told = new();
    private FirstPasswordPolicy _switches = FirstPasswordSwitches.Policy();

    public GiveFirstPasswordCommandHandlerTests() =>
        _hasher.Hash(Arg.Any<string>()).Returns(ci => $"hashed:{ci.Arg<string>()}");

    private User Person(UserRole role = UserRole.Trainee, string email = "mona@example.com", Guid? gym = null)
    {
        var user = User.Create(
            new NewUserDetails
            {
                Email = Email.Create(email).Value,
                PhoneNumber = PhoneNumber.Create("+201000000123").Value,
                PasswordHash = "old-hash",
                FirstName = "Mona",
                LastName = "Adel",
                Gender = Gender.Female
            },
            role);
        user.Activate();
        user.LinkToGym(new() { GymId = gym ?? GymId, Role = role, MemberNumber = "0007" });
        user.AddRefreshToken(RefreshToken.Create("phone", DateTime.UtcNow.AddDays(30)));
        user.ClearDomainEvents();
        _users.GetByIdWithRefreshTokensAsync(user.Id, Arg.Any<CancellationToken>()).Returns(user);
        return user;
    }

    private User Colleague(string? job)
    {
        var person = Person(UserRole.GymStaff);
        _jobs.GetSubRoleAsync(GymId, person.Id, Arg.Any<CancellationToken>()).Returns(job);
        return person;
    }

    private static PasswordGiver At(PasswordGiverRank rank) =>
        new(Giver, rank, rank == PasswordGiverRank.SuperAdmin ? null : GymId);

    private Task<Result<GivenFirstPassword>> GiveAsync(User person, string? email = null) =>
        SendAsync(new GiveFirstPasswordCommand(person.Id, At(PasswordGiverRank.Reception), email));

    private Task<Result<GivenFirstPassword>> SendAsync(GiveFirstPasswordCommand command)
    {
        var events = Substitute.For<IIntegrationEventPublisher>();
        events.Enqueue(Arg.Do<IIntegrationEvent>(_told.Add));
        var handOver = new FirstPasswordHandOver(new FirstPasswordIssuer(_switches, _hasher), _unitOfWork, events, Substitute.For<ISignInTries>());
        return new GiveFirstPasswordCommandHandler(_users, new PasswordReach(_jobs), handOver).Handle(command, CancellationToken.None);
    }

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

    // They used the app already: the shared one would let anybody in who knows their email.
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task It_is_one_of_their_own_each_time_whatever_the_switch_says(bool ownForEach)
    {
        var person = Person();
        _switches = ownForEach ? FirstPasswordSwitches.OwnForEach : FirstPasswordSwitches.Policy();

        var given = new[] { (await GiveAsync(person)).Value.InitialPassword, (await GiveAsync(person)).Value.InitialPassword };

        given.Should().OnlyHaveUniqueItems().And.NotContain(StaffCreatedAccount.DefaultPassword);
        person.OnFirstPassword.Should().BeTrue("they are asked for a new one when they sign in with it");
    }

    [Fact]
    public async Task Who_gave_it_is_written_down_and_the_password_is_not()
    {
        var person = Person();

        await GiveAsync(person);

        person.GetDomainEvents().Should().Equal(new FirstPasswordGivenDomainEvent(person.Id, GymId, Giver));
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
        (await SendAsync(new GiveFirstPasswordCommand(unknown, At(PasswordGiverRank.Reception), null))).Error.Should().Be(UserErrors.NotFound(unknown));
    }

    // Reception must not be able to take the manager's or the owner's account.
    [Theory]
    [InlineData(UserRole.GymStaff)]
    [InlineData(UserRole.GymOwner)]
    [InlineData(UserRole.PlatformAdmin)]
    public async Task Reception_gives_one_to_members_and_coaches_only(UserRole role)
    {
        var person = Person(role);
        await RefusedAsync(person, UserErrors.NotFound(person.Id));
    }

    [Theory]
    [InlineData(PasswordGiverRank.Owner, "Owner", true)]
    [InlineData(PasswordGiverRank.Owner, "Manager", true)]
    [InlineData(PasswordGiverRank.Owner, "Receptionist", true)]
    [InlineData(PasswordGiverRank.Owner, null, true)]
    [InlineData(PasswordGiverRank.Manager, "Receptionist", true)]
    [InlineData(PasswordGiverRank.Manager, "Manager", false)]
    [InlineData(PasswordGiverRank.Manager, "Owner", false)]
    [InlineData(PasswordGiverRank.Manager, null, false)]
    [InlineData(PasswordGiverRank.Reception, "Receptionist", false)]
    [InlineData(PasswordGiverRank.SuperAdmin, "Manager", false)]
    public async Task Who_forgot_theirs_at_the_desk_is_helped_from_above(PasswordGiverRank by, string? job, bool allowed)
    {
        var colleague = Colleague(job);

        var given = await SendAsync(new GiveFirstPasswordCommand(colleague.Id, At(by), null));

        given.IsSuccess.Should().Be(allowed);
        colleague.PasswordHash.Should().Be(allowed ? $"hashed:{given.Value.InitialPassword}" : "old-hash");
    }

    [Fact]
    public async Task A_manager_gives_nothing_to_another_gyms_receptionist()
    {
        var elsewhere = Person(UserRole.GymStaff, gym: Guid.NewGuid());
        _jobs.GetSubRoleAsync(default, default).ReturnsForAnyArgs("Receptionist");

        (await SendAsync(new GiveFirstPasswordCommand(elsewhere.Id, At(PasswordGiverRank.Manager), null))).Error.Should().Be(UserErrors.NotFound(elsewhere.Id));
    }

    // Whoever finds the owner's page left open must not be able to lock the owner out of it.
    [Fact]
    public async Task Nobody_gives_one_to_themselves()
    {
        var me = Colleague("Owner");

        (await SendAsync(new GiveFirstPasswordCommand(me.Id, new PasswordGiver(me.Id, PasswordGiverRank.Owner, GymId), null))).IsFailure.Should().BeTrue();
    }

    [Theory]
    [InlineData(PasswordGiverRank.SuperAdmin, true)]
    [InlineData(PasswordGiverRank.Owner, false)]
    [InlineData(PasswordGiverRank.Manager, false)]
    public async Task An_owner_is_helped_by_the_super_admin_alone(PasswordGiverRank by, bool allowed)
    {
        var owner = Person(UserRole.GymOwner);

        (await SendAsync(new GiveFirstPasswordCommand(owner.Id, At(by), null))).IsSuccess.Should().Be(allowed);
    }

    [Theory]
    [InlineData(UserRole.Trainee)]
    [InlineData(UserRole.Trainer)]
    [InlineData(UserRole.PlatformAdmin)]
    public async Task The_super_admin_gives_one_to_owners_only(UserRole role)
    {
        var person = Person(role);

        (await SendAsync(new GiveFirstPasswordCommand(person.Id, At(PasswordGiverRank.SuperAdmin), null))).Error.Should().Be(UserErrors.NotFound(person.Id));
    }

    [Theory]
    [InlineData(UserRole.Trainee, 1)]
    [InlineData(UserRole.Trainer, 1)]
    [InlineData(UserRole.GymStaff, 0)]
    public async Task A_member_or_a_coach_is_told_in_the_app_that_it_was_done(UserRole role, int told)
    {
        var person = Person(role);

        await SendAsync(new GiveFirstPasswordCommand(person.Id, At(PasswordGiverRank.Owner), null));

        _told.OfType<FirstPasswordGivenIntegrationEvent>().Count(e => e.UserId == person.Id && e.GymId == GymId).Should().Be(told);
    }

    [Fact]
    public async Task A_suspended_account_stays_suspended_and_keeps_its_password()
    {
        var person = Person();
        person.Suspend();
        await RefusedAsync(person, UserErrors.AccountSuspended);
    }

    // They deleted their account: the desk must not open it again, and is told that this is why.
    [Fact]
    public async Task A_deleted_account_stays_closed()
    {
        var person = Person();
        person.MarkDeleted();
        await RefusedAsync(person, UserErrors.AccountDeleted);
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
