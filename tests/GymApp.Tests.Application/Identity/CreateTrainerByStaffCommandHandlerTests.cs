using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.CreateTrainerByStaff;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.IntegrationEvents;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Tests.Application.Identity;

public class CreateTrainerByStaffCommandHandlerTests
{
    private static readonly Guid GymId = Guid.NewGuid();

    private readonly IUserRepository _userRepository = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IPasswordHasher _passwordHasher = Substitute.For<IPasswordHasher>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly CreateTrainerByStaffCommandHandler _sut;

    public CreateTrainerByStaffCommandHandlerTests()
    {
        _passwordHasher.Hash(Arg.Any<string>()).Returns(ci => $"hashed:{ci.Arg<string>()}");
        _sut = new CreateTrainerByStaffCommandHandler(_userRepository, _unitOfWork, _passwordHasher, _events, Substitute.For<IGymSeats>());
    }

    private static CreateTrainerByStaffCommand Command() =>
        new(GymId, "Omar", "Coach", "01001596189", "omar@example.com");

    private static User ExistingUser(UserRole role, string passwordHash = "own-hash")
    {
        var user = User.Create(
            new NewUserDetails
            {
                Email = Email.Create("omar@example.com").Value,
                PhoneNumber = PhoneNumber.Create("+201001596189").Value,
                PasswordHash = passwordHash,
                FirstName = "Omar",
                LastName = "Coach",
                Gender = Gender.Male
            },
            role);
        user.Activate();
        return user;
    }

    private void PhoneBelongsTo(User? user) =>
        _userRepository.GetByPhoneAsync(Arg.Any<PhoneNumber>(), Arg.Any<CancellationToken>()).Returns(user);

    // Without this the coach exists but never shows in the gym's list of coaches.
    private void TheGymIsToldAbout(Guid coachId) =>
        _events.Received(1).Enqueue(Arg.Is<UserLinkedToGymIntegrationEvent>(e =>
            e.UserId == coachId && e.GymId == GymId && e.Role == "Trainer"));

    // One gym at a time (Q3): a coach still working elsewhere is refused, not quietly "added".
    [Fact]
    public async Task Handle_TrainerStillAtAnotherGym_IsRefused()
    {
        var trainer = ExistingUser(UserRole.Trainer);
        trainer.LinkToGym(Guid.NewGuid(), UserRole.Trainer, section: null, memberNumber: null);
        PhoneBelongsTo(trainer);

        var result = await _sut.Handle(Command(), CancellationToken.None);

        result.Error.Should().Be(UserErrors.AlreadyActiveInAnotherGym);
        await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_NewTrainer_CreatesWithDefaultPasswordAndReturnsIt()
    {
        PhoneBelongsTo(null);
        _userRepository.GetByEmailAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>()).Returns((User?)null);
        User? added = null;
        await _userRepository.AddAsync(Arg.Do<User>(u => added = u), Arg.Any<CancellationToken>());

        var result = await _sut.Handle(Command(), CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        result.Value.InitialPassword.Should().Be("12345678");
        added.Should().NotBeNull();
        added!.PasswordHash.Should().Be("hashed:12345678");
        added.Status.Should().Be(UserStatus.Active);
        added.GymMemberships.Should().ContainSingle(m => m.IsActiveAs(GymId, UserRole.Trainer));
        TheGymIsToldAbout(added.Id);
        result.Value.UserId.Should().Be(added.Id);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_ExistingTrainerFromAnotherGym_LinksWithoutChangingPassword()
    {
        // Security: re-adding a coach by phone must never reset their password to the
        // well-known default, or any gym could log in as another gym's coach.
        var trainer = ExistingUser(UserRole.Trainer);
        PhoneBelongsTo(trainer);

        var result = await _sut.Handle(Command(), CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        result.Value.UserId.Should().Be(trainer.Id);
        result.Value.InitialPassword.Should().BeNull();
        trainer.PasswordHash.Should().Be("own-hash");
        _passwordHasher.DidNotReceive().Hash(Arg.Any<string>());
        trainer.GymMemberships.Should().Contain(m => m.GymId == GymId && m.IsActive && m.Role == UserRole.Trainer);
        TheGymIsToldAbout(trainer.Id);
        _userRepository.Received(1).Update(trainer);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_TrainerAlreadyAtThisGym_ReturnsThemWithoutSaving()
    {
        var trainer = ExistingUser(UserRole.Trainer);
        trainer.LinkToGym(GymId, UserRole.Trainer, section: null, memberNumber: null);
        PhoneBelongsTo(trainer);

        var result = await _sut.Handle(Command(), CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        result.Value.InitialPassword.Should().BeNull();
        trainer.PasswordHash.Should().Be("own-hash");
        await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_PhoneBelongsToTrainee_RejectsAsReserved()
    {
        PhoneBelongsTo(ExistingUser(UserRole.Trainee));

        var result = await _sut.Handle(Command(), CancellationToken.None);

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be(UserErrors.PhoneReservedForOtherRole.Code);
        await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }
}

public class CreateTrainerByStaffCommandValidatorTests
{
    private readonly CreateTrainerByStaffCommandValidator _validator = new();

    private static CreateTrainerByStaffCommand With(string? email) =>
        new(Guid.NewGuid(), "Omar", "Coach", "01001596189", email);

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("   ")]
    public void Email_is_required_because_trainers_sign_in_with_it(string? email) =>
        _validator.Validate(With(email)).IsValid.Should().BeFalse();

    [Fact]
    public void Invalid_email_is_rejected() =>
        _validator.Validate(With("not-an-email")).IsValid.Should().BeFalse();

    [Fact]
    public void Valid_email_passes() =>
        _validator.Validate(With("omar@example.com")).IsValid.Should().BeTrue();

    [Fact]
    public void The_form_needs_a_gym_a_full_name_and_a_phone()
    {
        var valid = With("omar@example.com");

        _validator.Validate(valid with { Phone = "1234567" }).IsValid.Should().BeTrue();
        new[]
        {
            valid with { GymId = Guid.Empty }, valid with { FirstName = "" }, valid with { LastName = "" },
            valid with { Phone = "" }, valid with { Phone = "123456" },
        }.Should().OnlyContain(c => !_validator.Validate(c).IsValid);
    }
}
