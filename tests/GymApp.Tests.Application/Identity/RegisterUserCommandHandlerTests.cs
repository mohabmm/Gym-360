using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Commands.RegisterUser;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Application.DTOs;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Modules.Identity.Application.Abstractions;

namespace GymApp.Tests.Application.Identity;

public class RegisterUserCommandHandlerTests
{
    private readonly IUserRepository _userRepository = Substitute.For<IUserRepository>();
    private readonly IUserConsentRepository _userConsentRepository = Substitute.For<IUserConsentRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IPasswordHasher _passwordHasher = Substitute.For<IPasswordHasher>();
    private readonly IJwtTokenService _jwtTokenService = Substitute.For<IJwtTokenService>();
    private readonly RegisterUserCommandHandler _sut;

    public RegisterUserCommandHandlerTests()
    {
        _sut = new RegisterUserCommandHandler(
            _userRepository, _userConsentRepository, _unitOfWork, _passwordHasher, _jwtTokenService);
    }

    private static RegisterUserCommand CreateValidCommand() =>
        new("test@example.com", "Password123!", "John", "Doe", "+201234567890", "Trainee");

    [Fact]
    public async Task Handle_ValidCommand_ReturnsSuccessWithTokens()
    {
        // Arrange
        var command = CreateValidCommand();
        _userRepository.ExistsAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>())
            .Returns(false);
        _passwordHasher.Hash(command.Password).Returns("hashed_password");
        _jwtTokenService.GenerateAccessTokenAsync(Arg.Any<User>(), Arg.Any<CancellationToken>())
            .Returns("access_token");
        _jwtTokenService.GenerateRefreshTokenAsync(Arg.Any<CancellationToken>())
            .Returns("refresh_token");
        _jwtTokenService.GetRefreshTokenExpiryTime().Returns(DateTime.UtcNow.AddDays(7));
        _jwtTokenService.GetAccessTokenExpiryTime().Returns(DateTime.UtcNow.AddHours(1));

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsSuccess.Should().BeTrue();
        result.Value.AccessToken.Should().Be("access_token");
        result.Value.RefreshToken.Should().Be("refresh_token");
        // Saved ready to use, and the refresh token the app got is the one on file.
        await _userRepository.Received(1).AddAsync(
            Arg.Is<User>(u => u.Status == UserStatus.Active && u.PasswordHash == "hashed_password"
                && u.PhoneNumber.Value == "+201234567890" && u.RefreshTokens.Single().Token == "refresh_token"),
            Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // PDPL: only the boxes the person ticked are recorded as agreed.
    [Theory]
    [InlineData(true, false, "data_processing")]
    [InlineData(false, true, "marketing")]
    [InlineData(true, true, "data_processing,marketing")]
    [InlineData(false, false, "")]
    public async Task Only_the_consents_the_person_ticked_are_recorded(bool dataProcessing, bool marketing, string recorded)
    {
        var consents = new List<string>();
        await _userConsentRepository.AddAsync(Arg.Do<UserConsent>(c => consents.Add(c.ConsentType)), Arg.Any<CancellationToken>());
        _passwordHasher.Hash(default!).ReturnsForAnyArgs("hashed_password");

        await _sut.Handle(
            CreateValidCommand() with { DataProcessingConsent = dataProcessing, MarketingConsent = marketing },
            CancellationToken.None);

        string.Join(",", consents).Should().Be(recorded);
    }

    [Fact]
    public async Task Handle_DuplicateEmail_ReturnsFailure()
    {
        // Arrange
        var command = CreateValidCommand();
        _userRepository.ExistsAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>())
            .Returns(true);

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be(UserErrors.EmailAlreadyExists.Code);
        await _userRepository.DidNotReceive().AddAsync(Arg.Any<User>(), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_InvalidEmail_ReturnsFailure()
    {
        // Arrange
        var command = new RegisterUserCommand(
            "invalid-email", "Password123!", "John", "Doe", "+201234567890", "Trainee");

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be(UserErrors.InvalidEmail.Code);
    }

    // Anyone can call the register endpoint without signing in, so it must only ever create
    // member and coach accounts. Before the fix "PlatformAdmin", "4" and "GymOwner" all worked.
    [Theory]
    [InlineData("InvalidRole")]
    [InlineData("PlatformAdmin")]
    [InlineData("platformadmin")]
    [InlineData("GymOwner")]
    [InlineData("GymStaff")]
    [InlineData("4")]
    [InlineData("3")]
    [InlineData("0")]
    [InlineData(" Trainer ")]
    [InlineData("Trainee,PlatformAdmin")]
    public async Task Handle_RoleNotOpenToSelfRegistration_IsRefusedAndNoUserIsCreated(string role)
    {
        // Arrange
        var command = CreateValidCommand() with { Role = role };
        _userRepository.ExistsAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>())
            .Returns(false);

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("User.InvalidRole");
        await _userRepository.DidNotReceive().AddAsync(Arg.Any<User>(), Arg.Any<CancellationToken>());
        await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData("Trainee", UserRole.Trainee)]
    [InlineData("Trainer", UserRole.Trainer)]
    [InlineData("trainer", UserRole.Trainer)]
    public async Task Handle_MemberOrCoachRole_CreatesAccountWithThatRole(string role, UserRole expected)
    {
        // Arrange
        var command = CreateValidCommand() with { Role = role };
        _userRepository.ExistsAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>())
            .Returns(false);
        _passwordHasher.Hash(command.Password).Returns("hashed_password");

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsSuccess.Should().BeTrue();
        await _userRepository.Received(1)
            .AddAsync(Arg.Is<User>(u => u.Role == expected), Arg.Any<CancellationToken>());
    }
}
