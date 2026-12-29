using GymApp.Modules.Identity.Application.Queries.LookupTraineeByPhone;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Tests.Application.Identity;

public class LookupTraineeByPhoneQueryHandlerTests
{
    private readonly IUserRepository _userRepository = Substitute.For<IUserRepository>();
    private readonly LookupTraineeByPhoneQueryHandler _sut;

    public LookupTraineeByPhoneQueryHandlerTests()
    {
        _sut = new LookupTraineeByPhoneQueryHandler(_userRepository);
    }

    private static User TraineeUser()
    {
        var email = Email.Create("mohab@example.com").Value;
        var phone = PhoneNumber.Create("+201000000123").Value;
        return User.Create(
            new NewUserDetails
            {
                Email = email,
                PhoneNumber = phone,
                PasswordHash = "hash",
                FirstName = "Mohab",
                LastName = "Test",
                Gender = Gender.Male
            },
            UserRole.Trainee);
    }

    [Fact]
    public async Task Handle_TraineeFound_ReturnsIdentity()
    {
        _userRepository.GetByPhoneAsync(Arg.Any<PhoneNumber>(), Arg.Any<CancellationToken>())
            .Returns(TraineeUser());

        // Unnormalized Egyptian local format must still resolve (normalizer → E.164).
        var result = await _sut.Handle(new LookupTraineeByPhoneQuery("01000000123"), CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        result.Value.FirstName.Should().Be("Mohab");
        result.Value.Phone.Should().Be("+201000000123");
    }

    [Fact]
    public async Task Handle_NoMatch_ReturnsNotFound()
    {
        _userRepository.GetByPhoneAsync(Arg.Any<PhoneNumber>(), Arg.Any<CancellationToken>())
            .Returns((User?)null);

        var result = await _sut.Handle(new LookupTraineeByPhoneQuery("01000000123"), CancellationToken.None);

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("User.NotFound");
    }

    // X-20: the desk makes a new account; the deleted one is not offered to be linked back.
    [Fact]
    public async Task A_deleted_account_is_nobody_to_link_back()
    {
        var gone = TraineeUser();
        gone.MarkDeleted();
        _userRepository.GetByPhoneAsync(Arg.Any<PhoneNumber>(), Arg.Any<CancellationToken>()).Returns(gone);
        _userRepository.GetByEmailAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>()).Returns(gone);

        var result = await _sut.Handle(new LookupTraineeByPhoneQuery("01000000123", "mohab@example.com"), CancellationToken.None);

        result.Error.Code.Should().Be("User.NotFound");
    }

    [Fact]
    public async Task Handle_MatchIsNotTrainee_ReturnsNotFound()
    {
        var email = Email.Create("trainer@example.com").Value;
        var phone = PhoneNumber.Create("+201000000123").Value;
        var trainer = User.Create(
            new NewUserDetails
            {
                Email = email,
                PhoneNumber = phone,
                PasswordHash = "hash",
                FirstName = "T",
                LastName = "R",
                Gender = Gender.Male
            },
            UserRole.Trainer);
        _userRepository.GetByPhoneAsync(Arg.Any<PhoneNumber>(), Arg.Any<CancellationToken>())
            .Returns(trainer);

        var result = await _sut.Handle(new LookupTraineeByPhoneQuery("01000000123"), CancellationToken.None);

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("User.NotFound");
    }

    // Somebody who changed their number: the desk typed the new one, and the email they always had.
    [Fact]
    public async Task Someone_with_a_new_phone_is_found_by_the_email_they_had()
    {
        _userRepository.GetByEmailAsync(Email.Create("mohab@example.com").Value, Arg.Any<CancellationToken>()).Returns(TraineeUser());

        var result = await _sut.Handle(new LookupTraineeByPhoneQuery("01555555555", " Mohab@example.com "), CancellationToken.None);

        result.Value.FirstName.Should().Be("Mohab");
        var stranger = result.Value.SeenBy(Guid.NewGuid());
        stranger.Phone.Should().EndWith("123").And.NotContain("1000000", "another gym's desk did not type this number");
    }

    [Fact]
    public async Task The_phone_comes_first_when_the_phone_and_the_email_are_of_two_people()
    {
        _userRepository.GetByPhoneAsync(Arg.Any<PhoneNumber>(), Arg.Any<CancellationToken>()).Returns(TraineeUser());

        var result = await _sut.Handle(new LookupTraineeByPhoneQuery("01000000123", "other@example.com"), CancellationToken.None);

        result.Value.Email.Should().Be("mohab@example.com");
        result.Value.SeenBy(Guid.NewGuid()).Phone.Should().Be("+201000000123", "the desk typed it itself");
        await _userRepository.DidNotReceive().GetByEmailAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task An_email_nobody_has_finds_nobody()
    {
        var result = await _sut.Handle(new LookupTraineeByPhoneQuery("", "nobody@example.com"), CancellationToken.None);

        result.Error.Code.Should().Be("User.NotFound");
    }
}
