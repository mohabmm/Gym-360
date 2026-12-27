using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Commands.RecordConsent;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Modules.Identity.Application.Abstractions;

namespace GymApp.Tests.Application.Identity;

public class RecordConsentCommandHandlerTests
{
    private readonly IUserRepository _userRepository = Substitute.For<IUserRepository>();
    private readonly IUserConsentRepository _consentRepository = Substitute.For<IUserConsentRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly RecordConsentCommandHandler _sut;

    public RecordConsentCommandHandlerTests()
    {
        _sut = new RecordConsentCommandHandler(_userRepository, _consentRepository, _unitOfWork);
    }

    [Fact]
    public async Task Handle_NewConsent_CreatesConsentRecord()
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
        _userRepository.GetByIdAsync(userId, Arg.Any<CancellationToken>()).Returns(user);
        _consentRepository.GetByUserIdAndTypeAsync(userId, "marketing", Arg.Any<CancellationToken>())
            .Returns((UserConsent?)null);

        var command = new RecordConsentCommand(userId, "marketing", true, "I agree", "192.168.1.1");

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsSuccess.Should().BeTrue();
        await _consentRepository.Received(1).AddAsync(
            Arg.Is<UserConsent>(c => c.UserId == userId && c.ConsentType == "marketing" && c.IsGranted
                && c.ConsentText == "I agree" && c.IpAddress == "192.168.1.1"),
            Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_ExistingConsentWithdraw_UpdatesConsent()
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
        _userRepository.GetByIdAsync(userId, Arg.Any<CancellationToken>()).Returns(user);

        var existingConsent = UserConsent.Create(userId, "marketing", "I agree", "192.168.1.1");
        _consentRepository.GetByUserIdAndTypeAsync(userId, "marketing", Arg.Any<CancellationToken>())
            .Returns(existingConsent);

        var command = new RecordConsentCommand(userId, "marketing", false, "Withdrawing", "192.168.1.1");

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsSuccess.Should().BeTrue();
        _consentRepository.Received(1).Update(existingConsent);
        existingConsent.IsGranted.Should().BeFalse();
        existingConsent.WithdrawnAt.Should().NotBeNull("the law asks when the member said no");
    }

    [Fact]
    public async Task Agreeing_again_after_withdrawing_counts_as_a_new_yes()
    {
        var consent = UserConsent.Create(Guid.NewGuid(), "marketing", "Old text", "10.0.0.1");
        consent.Withdraw();
        _userRepository.GetByIdAsync(consent.UserId, Arg.Any<CancellationToken>()).Returns(AdminUserManagementTestData.NewUser());
        _consentRepository.GetByUserIdAndTypeAsync(consent.UserId, "marketing", Arg.Any<CancellationToken>()).Returns(consent);

        await _sut.Handle(new RecordConsentCommand(consent.UserId, "marketing", true, "New text", "10.0.0.2"), CancellationToken.None);

        (consent.IsGranted, consent.WithdrawnAt, consent.ConsentText).Should().Be((true, null, "New text"));
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // Saying no to something never agreed to must not leave a "yes" on file.
    [Fact]
    public async Task Refusing_without_ever_agreeing_records_no_consent()
    {
        var userId = Guid.NewGuid();
        _userRepository.GetByIdAsync(userId, Arg.Any<CancellationToken>()).Returns(AdminUserManagementTestData.NewUser());

        await _sut.Handle(new RecordConsentCommand(userId, "marketing", false, "No", "10.0.0.2"), CancellationToken.None);

        await _consentRepository.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }

    [Fact]
    public async Task Handle_UserNotFound_ReturnsFailure()
    {
        // Arrange
        var userId = Guid.NewGuid();
        _userRepository.GetByIdAsync(userId, Arg.Any<CancellationToken>())
            .Returns((User?)null);

        var command = new RecordConsentCommand(userId, "marketing", true, "I agree", "192.168.1.1");

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("User.NotFound");
    }
}
