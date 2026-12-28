using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Tests.Application.Identity;

/// <summary>
/// Editing a member's phone used to skip the normaliser: "01000000123" answered 200 and the old
/// number stayed, and nothing stopped a number that already belonged to someone else.
/// </summary>
public class UserProfileUpdaterTests
{
    // AdminUserManagementTestData.NewUser() stores this number.
    private const string StoredPhone = "+201234567890";

    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly User _user = AdminUserManagementTestData.NewUser();
    private readonly UserProfileUpdater _sut;

    public UserProfileUpdaterTests()
    {
        _users.GetByIdAsync(_user.Id, Arg.Any<CancellationToken>()).Returns(_user);
        _sut = new UserProfileUpdater(_users, _unitOfWork);
    }

    private Task<UserProfileUpdateOutcome> Update(string? phone, string? firstName = null) =>
        _sut.UpdateAsync(_user.Id, new UserProfileChanges(firstName, null, phone), CancellationToken.None);

    [Theory]
    [InlineData("01000000123")]
    [InlineData("٠١٠٠٠٠٠٠١٢٣")]
    [InlineData("+201000000123")]
    public async Task UpdateAsync_NewPhoneInAnySpelling_IsStoredNormalised(string typed)
    {
        var outcome = await Update(typed);

        outcome.Should().Be(UserProfileUpdateOutcome.Updated);
        _user.PhoneNumber.Value.Should().Be("+201000000123");
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData("12")]
    [InlineData("not a phone")]
    [InlineData("+0000")]
    public async Task UpdateAsync_InvalidPhone_IsRefusedAndNothingIsSaved(string typed)
    {
        var outcome = await Update(typed, firstName: "Changed");

        outcome.Should().Be(UserProfileUpdateOutcome.InvalidPhone);
        _user.PhoneNumber.Value.Should().Be(StoredPhone);
        _user.FirstName.Should().Be("Mona");
        await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task UpdateAsync_PhoneOfAnotherAccount_IsRefusedAndNothingIsSaved()
    {
        var other = AdminUserManagementTestData.NewUser();
        _users.GetByPhoneAsync(PhoneNumber.Create("+201000000123").Value, Arg.Any<CancellationToken>())
            .Returns(other);

        var outcome = await Update("01000000123", firstName: "Changed");

        outcome.Should().Be(UserProfileUpdateOutcome.PhoneTaken);
        _user.PhoneNumber.Value.Should().Be(StoredPhone);
        _user.FirstName.Should().Be("Mona");
        await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // The edit screens send the phone box on every save, so a name-only edit arrives with the
    // current number (or a blank box). Neither may be treated as a change or as an error, and
    // the "already used" lookup must not run (two family members may share an old number).
    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("  ")]
    [InlineData(StoredPhone)]
    [InlineData("00201234567890")]
    public async Task UpdateAsync_BlankOrSamePhone_KeepsThePhoneAndStillSavesTheName(string? typed)
    {
        var outcome = await Update(typed, firstName: "Changed");

        outcome.Should().Be(UserProfileUpdateOutcome.Updated);
        _user.PhoneNumber.Value.Should().Be(StoredPhone);
        _user.FirstName.Should().Be("Changed");
        await _users.DidNotReceive().GetByPhoneAsync(Arg.Any<PhoneNumber>(), Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task UpdateAsync_LastNameOnly_KeepsTheFirstName()
    {
        await _sut.UpdateAsync(_user.Id, new UserProfileChanges(null, "Hassan", null), CancellationToken.None);

        (_user.FirstName, _user.LastName).Should().Be(("Mona", "Hassan"));
    }

    [Fact]
    public async Task UpdateAsync_UnknownUser_ReportsNotFound()
    {
        var outcome = await _sut.UpdateAsync(
            Guid.NewGuid(), new UserProfileChanges("A", "B", null), CancellationToken.None);

        outcome.Should().Be(UserProfileUpdateOutcome.UserNotFound);
    }
}
