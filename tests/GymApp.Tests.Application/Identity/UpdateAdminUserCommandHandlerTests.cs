using GymApp.Modules.Identity.Application.Commands.AdminUsers;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Tests.Application.Identity;

/// <summary>
/// The platform admin edits a user. A phone that could not be used was silently dropped: the edit
/// answered success and the old number stayed.
/// </summary>
public class UpdateAdminUserCommandHandlerTests
{
    private readonly IUserProfileUpdater _profileUpdater = Substitute.For<IUserProfileUpdater>();

    private Task<GymApp.Common.Domain.Result> EditWhenTheUpdateAnswers(UserProfileUpdateOutcome outcome)
    {
        var command = new UpdateAdminUserCommand(Guid.NewGuid(), "Mona", "Adel", "12");
        _profileUpdater.UpdateAsync(
                command.UserId, new UserProfileChanges("Mona", "Adel", "12"), Arg.Any<CancellationToken>())
            .Returns(outcome);
        return new UpdateAdminUserCommandHandler(_profileUpdater).Handle(command, CancellationToken.None);
    }

    [Theory]
    [InlineData(UserProfileUpdateOutcome.InvalidPhone, "User.InvalidPhoneNumber")]
    [InlineData(UserProfileUpdateOutcome.PhoneTaken, "User.Phone.AlreadyExists")]
    public async Task Handle_PhoneRefused_TellsTheAdminWhy(UserProfileUpdateOutcome outcome, string expectedCode)
    {
        var result = await EditWhenTheUpdateAnswers(outcome);

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be(expectedCode);
    }

    [Fact]
    public async Task Handle_EditSaved_Succeeds() =>
        (await EditWhenTheUpdateAnswers(UserProfileUpdateOutcome.Updated)).IsSuccess.Should().BeTrue();
}
