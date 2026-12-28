using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.AdminUsers;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Tests.Application.Identity;

/// <summary>A receptionist or a manager the owner adds: their first password comes from the server, like everybody's.</summary>
public class CreateGymStaffCommandHandlerTests
{
    private static readonly CreateGymStaffCommand Sara = new(Guid.NewGuid(), "sara@example.com", null, "Sara", "Desk", "01000000123");

    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IPasswordHasher _hasher = Substitute.For<IPasswordHasher>();
    private User? _saved;

    public CreateGymStaffCommandHandlerTests()
    {
        _hasher.Hash(Arg.Any<string>()).Returns(ci => $"hashed:{ci.Arg<string>()}");
        _users.AddAsync(Arg.Do<User>(u => _saved = u), Arg.Any<CancellationToken>());
    }

    private async Task<string?> AddAsync(CreateGymStaffCommand form, FirstPasswordPolicy? switches = null) =>
        (await new CreateGymStaffCommandHandler(
                _users, Substitute.For<IIdentityUnitOfWork>(), _hasher, new FirstPasswordIssuer(switches ?? FirstPasswordSwitches.Policy(), _hasher))
            .Handle(form, default)).Value.InitialPassword;

    [Theory]
    [InlineData(null)]
    [InlineData(" ")]
    public async Task With_no_password_typed_they_start_with_the_shared_one_and_the_owner_is_told(string? typed)
    {
        var form = Sara with { Password = typed };
        new CreateGymStaffCommandValidator().Validate(form).IsValid.Should().BeTrue();

        var told = await AddAsync(form);

        told.Should().Be(StaffCreatedAccount.DefaultPassword);
        (_saved!.PasswordHash, _saved.OnFirstPassword).Should().Be(($"hashed:{told}", true));
    }

    [Fact]
    public async Task Once_switched_on_they_start_with_one_of_their_own()
    {
        var told = await AddAsync(Sara, FirstPasswordSwitches.OwnForEach);

        told.Should().NotBe(StaffCreatedAccount.DefaultPassword);
        _saved!.PasswordHash.Should().Be($"hashed:{told}");
    }

    // Apps already on phones send the one the owner typed.
    [Fact]
    public async Task One_the_owner_typed_is_used_and_they_are_still_asked_for_their_own()
    {
        (await AddAsync(Sara with { Password = "Owner-typed-1" })).Should().BeNull();

        (_saved!.PasswordHash, _saved.OnFirstPassword).Should().Be(("hashed:Owner-typed-1", true));
    }

    // The owner must not be shown a password that does not open the account.
    [Fact]
    public async Task Someone_who_was_staff_at_another_gym_keeps_their_own_password()
    {
        var before = AdminUserManagementTestData.NewUser(UserRole.GymStaff);
        _users.GetByEmailAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>()).Returns(before);

        (await AddAsync(Sara)).Should().BeNull();

        (before.PasswordHash, before.OnFirstPassword).Should().Be(("hashed", false));
        before.GymMemberships.Should().ContainSingle(m => m.IsActiveAs(Sara.GymId, UserRole.GymStaff));
    }
}
