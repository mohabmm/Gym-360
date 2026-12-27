using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.AdminUsers;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;

namespace GymApp.Tests.Application.Identity;

public class DeleteAdminUserCommandHandlerTests
{
    private readonly IUserRepository _userRepository = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IGymRegistry _gymRegistry = Substitute.For<IGymRegistry>();
    private readonly IUserLockoutCache _lockoutCache = Substitute.For<IUserLockoutCache>();
    private readonly IUserDataPurger _purger = Substitute.For<IUserDataPurger>();
    private readonly DeleteAdminUserCommandHandler _sut;

    public DeleteAdminUserCommandHandlerTests()
    {
        _gymRegistry.GetByOwnerAsync(Arg.Any<Guid>(), Arg.Any<CancellationToken>())
            .Returns(Array.Empty<GymRegistration>());
        _sut = new DeleteAdminUserCommandHandler(_userRepository, _unitOfWork, _gymRegistry, _lockoutCache, _purger);
    }

    private User GivenUser(UserRole role = UserRole.Trainee)
    {
        var user = AdminUserManagementTestData.NewUser(role);
        _userRepository.GetByIdWithRefreshTokensAsync(user.Id, Arg.Any<CancellationToken>()).Returns(user);
        return user;
    }

    [Fact]
    public async Task Trainee_IsLockedOutThenErasedThenRemoved_InThatOrder()
    {
        var user = GivenUser();

        var result = await _sut.Handle(new DeleteAdminUserCommand(user.Id, Guid.NewGuid()), default);

        result.IsSuccess.Should().BeTrue();
        user.Status.Should().Be(UserStatus.Suspended);
        user.RefreshTokens.Should().OnlyContain(t => t.IsRevoked);
        Received.InOrder(() =>
        {
            _unitOfWork.SaveChangesAsync(Arg.Any<CancellationToken>());
            _lockoutCache.MarkDeletedAsync(user.Id, Arg.Any<CancellationToken>());
            _purger.PurgeAsync(user.Id, Arg.Any<CancellationToken>());
            _userRepository.DeleteSatelliteRecordsAsync(user.Id, Arg.Any<CancellationToken>());
            _userRepository.Remove(user);
            _unitOfWork.SaveChangesAsync(Arg.Any<CancellationToken>());
        });
    }

    // A gym is registered under its owner's user id (gyms added from the admin panel) or under the
    // owner record's id (older gyms). Only the second was checked, so deleting an owner could
    // leave a running gym with nobody to sign in to it.
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task OwnerWithGyms_IsRejectedAndNothingIsTouched(bool registeredUnderUserId)
    {
        var user = GivenUser(UserRole.GymOwner);
        user.LinkToOwner(Guid.NewGuid());
        var ownerId = registeredUnderUserId ? user.Id : user.OwnerId!.Value;
        _gymRegistry.GetByOwnerAsync(ownerId, Arg.Any<CancellationToken>())
            .Returns(new[] { new GymRegistration { GymId = Guid.NewGuid(), OwnerId = ownerId } });

        var result = await _sut.Handle(new DeleteAdminUserCommand(user.Id, Guid.NewGuid()), default);

        result.Error.Code.Should().Be("AdminUser.OwnerHasGyms.Conflict");
        user.Status.Should().Be(UserStatus.Active);
        _userRepository.DidNotReceive().Remove(Arg.Any<User>());
        await _purger.DidNotReceiveWithAnyArgs().PurgeAsync(default);
    }

    [Fact]
    public async Task OwnerWithNoGymsLeft_IsDeleted()
    {
        var user = GivenUser(UserRole.GymOwner);
        user.LinkToOwner(Guid.NewGuid());

        (await _sut.Handle(new DeleteAdminUserCommand(user.Id, Guid.NewGuid()), default)).IsSuccess.Should().BeTrue();

        _userRepository.Received(1).Remove(user);
    }

    [Theory]
    [InlineData(1, false)]
    [InlineData(2, true)]
    public async Task SuperAdmin_IsDeletedOnlyWhenAnotherSuperAdminRemains(int superAdminCount, bool deleted)
    {
        var user = GivenUser(UserRole.PlatformAdmin);
        _userRepository.GetPlatformAdminByUserIdAsync(user.Id, Arg.Any<CancellationToken>())
            .Returns(PlatformAdmin.Create(user.Id, AdminRole.SuperAdmin, null));
        _userRepository.CountSuperAdminsAsync(Arg.Any<CancellationToken>()).Returns(superAdminCount);

        var result = await _sut.Handle(new DeleteAdminUserCommand(user.Id, Guid.NewGuid()), default);

        result.IsSuccess.Should().Be(deleted);
        _userRepository.Received(deleted ? 1 : 0).Remove(user);
        if (!deleted)
            result.Error.Code.Should().Be("AdminUser.CannotDeleteLastSuperAdmin.Conflict");
    }

    [Fact]
    public async Task Self_IsRejected()
    {
        var me = Guid.NewGuid();

        var result = await _sut.Handle(new DeleteAdminUserCommand(me, me), default);

        result.Error.Code.Should().Be("AdminUser.CannotDeleteSelf");
    }
}
