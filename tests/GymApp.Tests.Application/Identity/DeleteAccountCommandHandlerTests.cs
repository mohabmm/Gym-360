using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Commands.DeleteAccount;
using GymApp.Modules.Identity.IntegrationEvents;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Modules.Identity.Application.Abstractions;
using MediatR;

namespace GymApp.Tests.Application.Identity;

public class DeleteAccountCommandHandlerTests
{
    private readonly IUserRepository _userRepository = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IPublisher _publisher = Substitute.For<IPublisher>();
    private readonly DeleteAccountCommandHandler _sut;

    public DeleteAccountCommandHandlerTests()
    {
        _sut = new DeleteAccountCommandHandler(_userRepository, _unitOfWork, _publisher);
    }

    [Fact]
    public async Task Handle_ExistingUser_MarksDeletedAndRevokeTokens()
    {
        // Arrange
        var userId = Guid.NewGuid();
        var user = User.Create(
            new NewUserDetails
            {
                Email = Email.Create("test@example.com").Value,
                PhoneNumber = PhoneNumber.Create("+201234567890").Value,
                PasswordHash = "hashed",
                FirstName = "John",
                LastName = "Doe",
                Gender = Gender.Male
            },
            UserRole.Trainee);
        var gym = Guid.NewGuid();
        user.LinkToGym(new GymMembershipDetails { GymId = gym, Role = UserRole.Trainee, MemberNumber = "100245" });
        user.AddRefreshToken(RefreshToken.Create("phone", DateTime.UtcNow.AddDays(30)));
        _userRepository.GetByIdWithRefreshTokensAsync(userId, Arg.Any<CancellationToken>())
            .Returns(user);

        var command = new DeleteAccountCommand(userId);

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsSuccess.Should().BeTrue();
        user.Status.Should().Be(UserStatus.Deleted);
        user.RefreshTokens.Should().ContainSingle().Which.IsRevoked.Should().BeTrue("their phone is signed out");
        // The other modules are told, with the 30 days the law gives before the data is erased.
        await _publisher.Received(1).Publish(
            Arg.Is<AccountDeletionRequestedIntegrationEvent>(e =>
                e.UserId == userId && e.ScheduledDeletionUtc > DateTime.UtcNow.AddDays(29) && e.MemberOf!.Single() == gym),
            Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_NonExistentUser_ReturnsNotFound()
    {
        // Arrange
        var userId = Guid.NewGuid();
        _userRepository.GetByIdWithRefreshTokensAsync(userId, Arg.Any<CancellationToken>())
            .Returns((User?)null);

        var command = new DeleteAccountCommand(userId);

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("User.NotFound");
    }
}
