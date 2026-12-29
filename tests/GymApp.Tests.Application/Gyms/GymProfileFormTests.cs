using GymApp.Modules.Gyms.Application.Commands.UpdateGym;
using GymApp.Modules.Gyms.Application.DTOs;

namespace GymApp.Tests.Application.Gyms;

/// <summary>What the owner may write in the gym's own details.</summary>
public class GymProfileFormTests
{
    private readonly UpdateGymCommandValidator _validator = new();

    private static UpdateGymCommand Named(string? name) => new(Guid.NewGuid(), name, null, null, null, null);

    private static UpdateGymCommand Reached(string phone) => Named("First") with { Contact = new ContactInfoDto("gym@example.com", phone, null) };

    [Theory]
    [InlineData("")]
    [InlineData("   ")]
    public void A_gym_cannot_be_left_without_a_name(string name) =>
        _validator.Validate(Named(name)).Errors.Should().ContainSingle().Which.ErrorMessage.Should().Be("The gym needs a name.");

    [Fact]
    public void A_name_that_is_not_sent_stays_as_it_is() => _validator.Validate(Named(null)).IsValid.Should().BeTrue();

    [Theory]
    [InlineData("01012345678")]
    [InlineData("+20 101 234 5678")]
    [InlineData("(02) 2345-6789")]
    [InlineData("19123")]
    [InlineData("٠١٠١٢٣٤٥٦٧٨")]
    public void A_mobile_a_landline_or_a_hotline_is_accepted_however_it_is_written(string phone) =>
        _validator.Validate(Reached(phone)).IsValid.Should().BeTrue();

    [Theory]
    [InlineData("")]
    [InlineData("abc")]
    [InlineData("1234")]
    [InlineData("0101234567x")]
    [InlineData("0101234567890123")]
    public void A_phone_nobody_can_call_is_refused_in_words(string phone) =>
        _validator.Validate(Reached(phone)).Errors.Select(e => e.ErrorMessage).Distinct().Should().Equal("The phone number is not valid.");
}
