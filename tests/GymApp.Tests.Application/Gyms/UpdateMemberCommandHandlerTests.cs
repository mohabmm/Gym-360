using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Application.Commands.UpdateMember;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Tests.Application.Gyms;

/// <summary>
/// Reception edits a member's name / phone / section. A phone the Identity module refuses used
/// to be swallowed: the edit answered 200 and the old number stayed.
/// </summary>
public class UpdateMemberCommandHandlerTests
{
    private static readonly Guid GymId = Guid.NewGuid();
    private static readonly Guid MemberId = Guid.NewGuid();

    private readonly IGymMemberRepository _members = Substitute.For<IGymMemberRepository>();
    private readonly IUserProfileUpdater _profileUpdater = Substitute.For<IUserProfileUpdater>();
    private readonly IUserProfileLookup _profiles = Substitute.For<IUserProfileLookup>();
    private readonly IGymsUnitOfWork _unitOfWork = Substitute.For<IGymsUnitOfWork>();
    private readonly GymMember _member = GymMember.Create(GymId, MemberId, "M-001", "Mixed");
    private readonly UpdateMemberCommandHandler _sut;

    public UpdateMemberCommandHandlerTests()
    {
        _members.GetAsync(GymId, MemberId, Arg.Any<CancellationToken>()).Returns(_member);
        _sut = new UpdateMemberCommandHandler(_members, _profileUpdater, _profiles, _unitOfWork);
    }

    private void ProfileUpdateAnswers(UserProfileUpdateOutcome outcome) =>
        _profileUpdater.UpdateAsync(MemberId, Arg.Any<UserProfileChanges>(), Arg.Any<CancellationToken>())
            .Returns(outcome);

    private Task<GymApp.Common.Domain.Result> Edit(string? name, string? phone, string? section = null) =>
        _sut.Handle(new UpdateMemberCommand(GymId, MemberId, name, phone, section), CancellationToken.None);

    [Theory]
    [InlineData(UserProfileUpdateOutcome.InvalidPhone, "User.InvalidPhoneNumber")]
    [InlineData(UserProfileUpdateOutcome.PhoneTaken, "User.Phone.AlreadyExists")]
    public async Task Handle_PhoneRefused_FailsWithThatErrorAndSavesNothing(
        UserProfileUpdateOutcome outcome, string expectedCode)
    {
        ProfileUpdateAnswers(outcome);

        var result = await Edit("Ahmed Mohamed", "12", section: "Women");

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be(expectedCode);
        await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_ValidEdit_PassesNameAndPhoneOnAndSavesTheSection()
    {
        ProfileUpdateAnswers(UserProfileUpdateOutcome.Updated);

        var result = await Edit("Ahmed Mohamed Ali", "01000000123", section: "Women");

        result.IsSuccess.Should().BeTrue();
        _member.Section.Should().Be("Women");
        await _profileUpdater.Received(1).UpdateAsync(
            MemberId,
            new UserProfileChanges("Ahmed", "Mohamed Ali", "01000000123"),
            Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    private Task NameShouldBecomeAsync(string first, string last) =>
        _profileUpdater.Received(1).UpdateAsync(MemberId, new UserProfileChanges(first, last, null), Arg.Any<CancellationToken>());

    // Only the phone was changed, and every greeting said «عبد» from then on.
    [Fact]
    public async Task First_and_last_name_stay_as_they_were_typed()
    {
        ProfileUpdateAnswers(UserProfileUpdateOutcome.Updated);

        await _sut.Handle(
            new UpdateMemberCommand(GymId, MemberId, null, null, null) { FirstName = " محمد أحمد ", LastName = "الشناوي" }, CancellationToken.None);

        await NameShouldBecomeAsync("محمد أحمد", "الشناوي");
    }

    [Fact]
    public async Task An_older_app_that_sends_the_same_name_joined_does_not_cut_it_elsewhere()
    {
        ProfileUpdateAnswers(UserProfileUpdateOutcome.Updated);
        _profiles.GetProfileAsync(MemberId, Arg.Any<CancellationToken>())
            .Returns(new UserProfileInfo { Id = MemberId, Email = "m@test.com", FirstName = "محمد أحمد", LastName = "الشناوي", Role = "trainee", Status = "active" });

        await Edit("محمد أحمد الشناوي", phone: null);

        await NameShouldBecomeAsync("محمد أحمد", "الشناوي");
    }

    [Theory]
    [InlineData("عبد الرحمن محمد", "عبد الرحمن", "محمد")]
    [InlineData("أبو بكر حسن", "أبو بكر", "حسن")]
    [InlineData("منة الله علي", "منة الله", "علي")]
    [InlineData("عبد الله", "عبد الله", "")]
    public async Task A_name_of_two_words_is_not_cut_in_the_middle(string typed, string first, string last)
    {
        ProfileUpdateAnswers(UserProfileUpdateOutcome.Updated);

        await Edit(typed, phone: null);

        await NameShouldBecomeAsync(first, last);
    }

    [Fact]
    public async Task Handle_SectionOnly_DoesNotTouchTheProfile()
    {
        var result = await Edit(name: null, phone: null, section: "Men");

        result.IsSuccess.Should().BeTrue();
        await _profileUpdater.DidNotReceive().UpdateAsync(
            Arg.Any<Guid>(), Arg.Any<UserProfileChanges>(), Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_OneWordName_ClearsTheLastName()
    {
        ProfileUpdateAnswers(UserProfileUpdateOutcome.Updated);

        await Edit(" Ahmed ", phone: null);

        await _profileUpdater.Received(1).UpdateAsync(
            MemberId, new UserProfileChanges("Ahmed", "", null), Arg.Any<CancellationToken>());
        _members.Received(1).Update(_member);
    }

    // The account behind the roster row is gone: the edit answered "saved" and nothing changed.
    [Fact]
    public async Task Handle_MemberWithoutAnAccount_IsNotReportedAsSaved()
    {
        ProfileUpdateAnswers(UserProfileUpdateOutcome.UserNotFound);

        var result = await Edit("Ahmed Mohamed", phone: null);

        result.IsFailure.Should().BeTrue();
        await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }
}
