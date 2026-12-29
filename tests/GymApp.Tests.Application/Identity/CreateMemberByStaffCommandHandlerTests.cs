using GymApp.Modules.Identity.Application.Commands.UpdateProfile;
using GymApp.Modules.Identity.Application.Commands.AdminUsers;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.CreateMemberByStaff;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Tests.Application.Identity;

public class CreateMemberByStaffCommandHandlerTests
{
    private readonly IUserRepository _userRepository = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IPasswordHasher _passwordHasher = Substitute.For<IPasswordHasher>();
    private readonly CreateMemberByStaffCommandHandler _sut;

    public CreateMemberByStaffCommandHandlerTests()
    {
        _passwordHasher.Hash(Arg.Any<string>()).Returns("hashed");
        _sut = Desk(FirstPasswordSwitches.Policy());
    }

    private CreateMemberByStaffCommandHandler Desk(FirstPasswordPolicy switches) =>
        new(_userRepository, _unitOfWork, new FirstPasswordIssuer(switches, _passwordHasher), new LivingAccount(_unitOfWork));

    private static CreateMemberByStaffCommand Command(string? email = "new@example.com") =>
        new("Mohab", "Test", "01000000123", email);

    private static User ExistingUser(UserRole role)
    {
        var email = Email.Create("someone.else@example.com").Value;
        var phone = PhoneNumber.Create("+201000000123").Value;
        return User.Create(
            new NewUserDetails
            {
                Email = email,
                PhoneNumber = phone,
                PasswordHash = "hash",
                FirstName = "Someone",
                LastName = "Else",
                Gender = Gender.Male
            },
            role);
    }

    [Fact]
    public async Task Handle_NewPhoneAndEmail_CreatesMember()
    {
        _userRepository.GetByPhoneAsync(Arg.Any<PhoneNumber>(), Arg.Any<CancellationToken>())
            .Returns((User?)null);
        _userRepository.GetByEmailAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>())
            .Returns((User?)null);

        var result = await _sut.Handle(Command(), CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        await _userRepository.Received(1).AddAsync(
            Arg.Is<User>(u => u.Role == UserRole.Trainee && u.Status == UserStatus.Active
                && u.PhoneNumber.Value == "+201000000123" && u.Email.Value == "new@example.com" && u.FirstName == "Mohab"),
            Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Each_new_member_starts_with_the_shared_password_and_is_asked_for_a_new_one()
    {
        var saved = new List<User>();
        await _userRepository.AddAsync(Arg.Do<User>(saved.Add), Arg.Any<CancellationToken>());
        _passwordHasher.Hash(StaffCreatedAccount.DefaultPassword).Returns("hashed-shared");

        var told = await _sut.Handle(Command(), default);

        told.Value.InitialPassword.Should().Be(StaffCreatedAccount.DefaultPassword);
        saved.Should().ContainSingle(u => u.PasswordHash == "hashed-shared" && u.OnFirstPassword);
    }

    [Fact]
    public async Task Once_switched_on_each_new_member_gets_a_password_of_their_own_and_the_desk_is_told_it()
    {
        var desk = Desk(FirstPasswordSwitches.OwnForEach);
        var saved = new List<User>();
        await _userRepository.AddAsync(Arg.Do<User>(saved.Add), Arg.Any<CancellationToken>());
        _passwordHasher.Hash(Arg.Any<string>()).Returns(ci => $"hashed:{ci.Arg<string>()}");

        var told = new[] { await desk.Handle(Command(), default), await desk.Handle(Command(), default) };

        saved.Select(u => (u.Id, u.PasswordHash)).Should()
            .Equal(told.Select(t => (t.Value.UserId, $"hashed:{t.Value.InitialPassword}")));
        told[0].Value.InitialPassword.Should().NotBe(told[1].Value.InitialPassword);
        saved.Should().OnlyContain(u => u.OnFirstPassword);
    }

    [Fact]
    public async Task Handle_PhoneBelongsToExistingTrainee_RejectsWithoutCreatingOrMerging()
    {
        // The reported bug: staff-create used to silently return the existing trainee,
        // surfacing a different person's identity. It must now reject with 409 instead.
        _userRepository.GetByPhoneAsync(Arg.Any<PhoneNumber>(), Arg.Any<CancellationToken>())
            .Returns(ExistingUser(UserRole.Trainee));

        var result = await _sut.Handle(Command(), CancellationToken.None);

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be(UserErrors.MemberPhoneAlreadyExists.Code);
        // No silent reuse: the existing account is neither mutated nor re-saved.
        await _userRepository.DidNotReceive().AddAsync(Arg.Any<User>(), Arg.Any<CancellationToken>());
        _userRepository.DidNotReceive().Update(Arg.Any<User>());
        await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_PhoneBelongsToNonTrainee_RejectsAsReserved()
    {
        _userRepository.GetByPhoneAsync(Arg.Any<PhoneNumber>(), Arg.Any<CancellationToken>())
            .Returns(ExistingUser(UserRole.Trainer));

        var result = await _sut.Handle(Command(), CancellationToken.None);

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be(UserErrors.PhoneReservedForOtherRole.Code);
        await _userRepository.DidNotReceive().AddAsync(Arg.Any<User>(), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_EmailBelongsToACoach_RejectsAsReserved()
    {
        _userRepository.GetByEmailAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>()).Returns(ExistingUser(UserRole.Trainer));

        var result = await _sut.Handle(Command(), CancellationToken.None);

        result.Error.Code.Should().Be(UserErrors.EmailReservedForOtherRole.Code);
    }

    [Fact]
    public async Task Handle_EmailBelongsToExistingTrainee_Rejects()
    {
        _userRepository.GetByPhoneAsync(Arg.Any<PhoneNumber>(), Arg.Any<CancellationToken>())
            .Returns((User?)null);
        _userRepository.GetByEmailAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>())
            .Returns(ExistingUser(UserRole.Trainee));

        var result = await _sut.Handle(Command(), CancellationToken.None);

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be(UserErrors.MemberEmailAlreadyExists.Code);
        await _userRepository.DidNotReceive().AddAsync(Arg.Any<User>(), Arg.Any<CancellationToken>());
    }
}

public class CreateMemberByStaffCommandValidatorTests
{
    private readonly CreateMemberByStaffCommandValidator _validator = new();

    private static CreateMemberByStaffCommand With(string? email) => new("Sara", "Member", "01000000123", email);

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("   ")]
    public void Email_is_required_because_members_sign_in_with_it(string? email) =>
        _validator.Validate(With(email)).IsValid.Should().BeFalse();

    [Fact]
    public void Valid_email_passes() =>
        _validator.Validate(With("sara@example.com")).IsValid.Should().BeTrue();

    private static readonly CreateMemberByStaffCommand Sara = With("sara@example.com");

    // Reception's form: a name, a phone, and a national ID only when it is a full one.
    public static TheoryData<CreateMemberByStaffCommand> Complete => new()
    {
        Sara with { Phone = "1234567" },
        Sara with { NationalId = "" },
        // A name of one word is a name: the site used to write it twice, «دينا دينا».
        Sara with { FirstName = "دينا", LastName = "" },
        Sara with { NationalId = "29805200101234" },
    };

    public static TheoryData<CreateMemberByStaffCommand> Incomplete => new()
    {
        Sara with { FirstName = "" },
        Sara with { LastName = new string('x', 101) },
        Sara with { Phone = "" },
        Sara with { Phone = "123456" },
        Sara with { NationalId = "2980520010123" },
        Sara with { NationalId = "2980520010123X" },
    };

    [Theory]
    [MemberData(nameof(Complete))]
    public void A_form_with_a_name_a_phone_and_a_whole_national_id_if_any_is_accepted(CreateMemberByStaffCommand form) =>
        _validator.Validate(form).IsValid.Should().BeTrue();

    [Theory]
    [MemberData(nameof(Incomplete))]
    public void A_form_without_a_name_a_phone_or_with_a_broken_national_id_is_refused(CreateMemberByStaffCommand form) =>
        _validator.Validate(form).IsValid.Should().BeFalse();
}

public class NewColleagueFormTests
{
    [Fact]
    public void A_colleague_with_a_name_of_one_word_can_be_added()
    {
        var nada = new CreateGymStaffCommand(Guid.NewGuid(), "nada@example.com", null, "Nada", "", null);

        new CreateGymStaffCommandValidator().Validate(nada).IsValid.Should().BeTrue();
        new CreateGymStaffCommandValidator().Validate(nada with { FirstName = "" }).IsValid.Should().BeFalse();
    }
}

public class NameOfOneWordProfileTests
{
    // Added by the desk as «دينا» alone, she changes her photo in the app: her empty family name goes along.
    [Fact]
    public void Someone_with_a_name_of_one_word_can_save_their_own_profile()
    {
        var profile = new UpdateProfileCommand(Guid.NewGuid(), "دينا", "", null, null, null, null, null);

        new UpdateProfileCommandValidator().Validate(profile).IsValid.Should().BeTrue();
        new UpdateProfileCommandValidator().Validate(profile with { FirstName = "" }).IsValid.Should().BeFalse();
    }
}
