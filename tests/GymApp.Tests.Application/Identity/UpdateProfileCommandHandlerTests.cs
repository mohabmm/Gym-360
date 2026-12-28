using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.UpdateProfile;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Tests.Application.Identity;

/// <summary>
/// A member or coach edits their own profile in the app. The app says "changes saved", so
/// everything they typed must be saved and everything they left out must stay.
/// </summary>
public class UpdateProfileCommandHandlerTests
{
    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly User _mona = AdminUserManagementTestData.NewUser(); // Mona Adel, +201234567890, female

    public UpdateProfileCommandHandlerTests() =>
        _users.GetByIdAsync(_mona.Id, Arg.Any<CancellationToken>()).Returns(_mona);

    private UpdateProfileCommand NoChange() => new(_mona.Id, null, null, null, null, null, null, null);

    private async Task<string> SaveAsync(UpdateProfileCommand command)
    {
        var result = await new UpdateProfileCommandHandler(_users, _unitOfWork).Handle(command, CancellationToken.None);
        return result.IsSuccess ? "saved" : result.Error.Code;
    }

    // The coach app sends the phone box and the member app the gender; both were thrown away
    // while the app said "changes saved".
    [Theory]
    [InlineData("01000000123")]
    [InlineData("٠١٠٠٠٠٠٠١٢٣")]
    [InlineData("+201000000123")]
    public async Task A_new_phone_is_saved_however_it_was_typed(string typed)
    {
        (await SaveAsync(NoChange() with { Phone = typed })).Should().Be("saved");

        _mona.PhoneNumber.Value.Should().Be("+201000000123");
    }

    [Theory]
    [InlineData("male", Gender.Male)]
    [InlineData("Female", Gender.Female)]
    [InlineData("99", Gender.Female)]
    public async Task The_gender_picked_in_the_app_is_saved_and_nonsense_is_ignored(string picked, Gender saved)
    {
        await SaveAsync(NoChange() with { Gender = picked });

        _mona.Gender.Should().Be(saved);
    }

    [Fact]
    public async Task A_phone_that_is_not_a_number_is_refused_and_nothing_is_saved()
    {
        (await SaveAsync(NoChange() with { Phone = "12", FirstName = "Changed" })).Should().Be("User.InvalidPhoneNumber");

        _mona.FirstName.Should().Be("Mona");
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task A_phone_that_belongs_to_someone_else_is_refused_and_nothing_is_saved()
    {
        _users.GetByPhoneAsync(PhoneNumber.Create("+201000000123").Value, Arg.Any<CancellationToken>())
            .Returns(AdminUserManagementTestData.NewUser());

        (await SaveAsync(NoChange() with { Phone = "01000000123", FirstName = "Changed" })).Should().Be("User.Phone.AlreadyExists");

        (_mona.FirstName, _mona.PhoneNumber.Value).Should().Be(("Mona", "+201234567890"));
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task What_the_form_leaves_out_stays_as_it_was()
    {
        await SaveAsync(NoChange() with { LastName = "Hassan", DateOfBirth = "1998-05-20", Language = "English", ProfilePhotoUrl = "p.jpg" });
        await SaveAsync(NoChange() with { FirstName = "Mai" });

        (_mona.FirstName, _mona.LastName, _mona.PhoneNumber.Value).Should().Be(("Mai", "Hassan", "+201234567890"));
        (_mona.DateOfBirth, _mona.Language, _mona.ProfilePhotoUrl).Should().Be((new DateTime(1998, 5, 20), Language.English, "p.jpg"));
        await _unitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
    }
}
