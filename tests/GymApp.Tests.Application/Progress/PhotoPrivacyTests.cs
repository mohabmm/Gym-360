using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Media;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.Commands.DeleteProgressPhoto;
using GymApp.Modules.Progress.Application.SuccessStories;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Tests.Application.Progress;

/// <summary>
/// Body photos are the most private thing in the app: who may open one, and what happens to the
/// file and to a shared story when the member deletes it.
/// </summary>
public sealed class PhotoPrivacyTests
{
    private static readonly DateTime Now = new(2026, 12, 20, 10, 0, 0, DateTimeKind.Utc);

    private readonly Guid _member = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _gym = Guid.NewGuid();
    private readonly IProgressPhotoRepository _photos = Substitute.For<IProgressPhotoRepository>();
    private readonly ISuccessStoryRepository _stories = Substitute.For<ISuccessStoryRepository>();
    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();
    private readonly IMediaStorage _media = Substitute.For<IMediaStorage>();
    private readonly IProgressUnitOfWork _unitOfWork = Substitute.For<IProgressUnitOfWork>();
    private readonly ProgressPhoto _photo;
    private readonly SuccessStory _story;

    public PhotoPrivacyTests()
    {
        _photo = ProgressPhoto.Create(_member, _gym, new ProgressPhotoDetails
        {
            PhotoUrl = "x", ThumbnailUrl = "x", Angle = PhotoAngle.Front, Date = new DateOnly(2026, 9, 1),
        }).Value;
        _photo.AttachFile("front.jpg");
        _photos.GetByIdAsync(_photo.Id, Arg.Any<CancellationToken>()).Returns(_photo);
        _assignments.GetClientsForTrainerAsync(_coach, _gym, Arg.Any<CancellationToken>()).Returns(new List<Guid> { _member });

        _story = SuccessStory.Submit(new SuccessStorySubmission
        {
            UserId = _member, GymId = _gym, ConsentText = "أوافق", NowUtc = Now,
            Before = new StoryPhoto(_photo.Id, _member, _photo.Date, true),
            After = new StoryPhoto(Guid.NewGuid(), _member, _photo.Date.AddDays(60), true),
        }).Value;
        _stories.GetByIdAsync(_story.Id, Arg.Any<CancellationToken>()).Returns(_story);
        _stories.GetUsingPhotoAsync(_photo.Id, Arg.Any<CancellationToken>()).Returns([_story]);
    }

    private async Task<bool> CanOpenPhoto(Guid caller, Guid? gym = null) =>
        (await new GetProgressPhotoFileQueryHandler(_photos, _assignments)
            .Handle(new GetProgressPhotoFileQuery(caller, gym ?? _gym, _photo.Id), default)).IsSuccess;

    private async Task<bool> CanOpenStoryPhoto(Guid caller, bool staff = false, Guid? gym = null) =>
        (await new GetSuccessStoryPhotoQueryHandler(_stories, _photos)
            .Handle(new GetSuccessStoryPhotoQuery(caller, gym ?? _gym, _story.Id, After: false, staff), default)).IsSuccess;

    private Task<Result> Delete(Guid by)
    {
        var clock = Substitute.For<IDateTimeProvider>();
        clock.UtcNow.Returns(Now);
        return new DeleteProgressPhotoCommandHandler(_photos, _unitOfWork, _stories, _media, clock)
            .Handle(new DeleteProgressPhotoCommand(by, _photo.Id), default);
    }

    [Fact]
    public async Task The_coach_opens_a_photo_only_while_the_member_shares_it()
    {
        (await CanOpenPhoto(_member)).Should().BeTrue();
        (await CanOpenPhoto(_coach)).Should().BeFalse();

        _photo.ShareWithTrainer();
        (await CanOpenPhoto(_coach)).Should().BeTrue();
        (await CanOpenPhoto(Guid.NewGuid())).Should().BeFalse("another coach is not his coach");
        (await CanOpenPhoto(_coach, gym: Guid.NewGuid())).Should().BeFalse();

        _photo.UnshareWithTrainer();
        (await CanOpenPhoto(_coach)).Should().BeFalse();
    }

    [Fact]
    public async Task A_story_photo_is_open_to_the_gym_only_between_approval_and_withdrawal()
    {
        var anyone = Guid.NewGuid();
        (await CanOpenStoryPhoto(anyone)).Should().BeFalse();
        (await CanOpenStoryPhoto(anyone, staff: true)).Should().BeTrue("staff review it");

        _story.Approve(Guid.NewGuid(), Now);
        (await CanOpenStoryPhoto(anyone)).Should().BeTrue();
        (await CanOpenStoryPhoto(anyone, staff: true, gym: Guid.NewGuid())).Should().BeFalse();

        _story.Withdraw(Now);
        (await CanOpenStoryPhoto(anyone)).Should().BeFalse();
        (await CanOpenStoryPhoto(anyone, staff: true)).Should().BeFalse();
        (await CanOpenStoryPhoto(_member)).Should().BeTrue();
    }

    [Fact]
    public async Task Deleting_a_photo_removes_the_file_and_takes_down_its_story()
    {
        _story.Approve(Guid.NewGuid(), Now);

        (await Delete(_member)).IsSuccess.Should().BeTrue();

        _photos.Received(1).Delete(_photo);
        await _media.Received(1).DeleteAsync("front.jpg", Arg.Any<CancellationToken>());
        _story.Status.Should().Be(SuccessStoryStatus.Withdrawn);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Nobody_deletes_someone_elses_photo()
    {
        (await Delete(_coach)).Error.Should().Be(ProgressErrors.PhotoNotFound);

        _photos.DidNotReceiveWithAnyArgs().Delete(default!);
        await _media.DidNotReceiveWithAnyArgs().DeleteAsync(default!, default);
        _story.Status.Should().Be(SuccessStoryStatus.Pending);
    }
}
