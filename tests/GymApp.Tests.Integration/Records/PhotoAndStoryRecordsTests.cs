using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;
using GymApp.Modules.Progress.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Records;

/// <summary>Photos of a member's body, and the stories made of them: whose they are and who may be shown them.</summary>
public sealed class PhotoAndStoryRecordsTests : RecordsTest
{
    private readonly RecordShelf _shelf;

    public PhotoAndStoryRecordsTests(IntegrationTestWebAppFactory factory) : base(factory) => _shelf = RecordShelf.Of<ProgressDbContext>(factory);

    private ProgressPhoto Photo() => ProgressPhoto.Create(Member, Gym, new ProgressPhotoDetails { PhotoUrl = "p", ThumbnailUrl = "p", Angle = PhotoAngle.Front, Date = Day }).Value;

    [Fact]
    public async Task A_members_photos_are_theirs_in_that_gym_newest_first()
    {
        var today = await _shelf.PutAsync(Photo);
        var lastWeek = await _shelf.PutAsync(Photo, (nameof(ProgressPhoto.Date), Day.AddDays(-7)));
        var lastMonth = await _shelf.PutAsync(Photo, (nameof(ProgressPhoto.Date), Day.AddDays(-30)));
        await _shelf.PutNeighboursAsync(Photo, (nameof(ProgressPhoto.UserId), Another), (nameof(ProgressPhoto.GymId), Another));
        var photos = GetService<IProgressPhotoRepository>();

        (await photos.GetByUserAsync(Member, Gym, new PageRequest(1, 2))).Select(p => p.Id).Should().Equal(today.Id, lastWeek.Id);
        (await photos.GetByUserAsync(Member, Gym, new PageRequest(2, 2))).Select(p => p.Id).Should().Equal(lastMonth.Id);
        (await photos.GetCountAsync(Member, Gym)).Should().Be(3);
    }

    [Fact]
    public async Task Every_photo_of_one_day_is_on_one_page_and_only_one()
    {
        for (var i = 0; i < 6; i++)
            await _shelf.PutAsync(Photo, (nameof(ProgressPhoto.CreatedAt), Noon.AddMinutes(-i)));
        var photos = GetService<IProgressPhotoRepository>();

        var pages = new List<ProgressPhoto>();
        for (var page = 1; page <= 3; page++)
            pages.AddRange(await photos.GetByUserAsync(Member, Gym, new PageRequest(page, 2)));

        pages.Select(p => p.CreatedAt).Should().OnlyHaveUniqueItems().And.HaveCount(6).And.BeInDescendingOrder();
    }

    private SuccessStory Story() => SuccessStory.Submit(new SuccessStorySubmission
    {
        UserId = Member, GymId = Gym, ConsentText = "أوافق", NowUtc = Noon,
        Before = new StoryPhoto(Guid.NewGuid(), Member, Day.AddDays(-60), true),
        After = new StoryPhoto(Guid.NewGuid(), Member, Day, true),
    }).Value;

    private static (string, object?) Is(SuccessStoryStatus status) => (nameof(SuccessStory.Status), status);

    private static (string, object?) SentOn(DateTime day) => (nameof(SuccessStory.CreatedAt), day);

    [Fact]
    public async Task Stories_are_read_by_member_and_by_what_the_gym_decided_newest_first()
    {
        var old = await _shelf.PutAsync(Story, Is(SuccessStoryStatus.Approved), SentOn(Noon.AddDays(-9)));
        var last = await _shelf.PutAsync(Story, Is(SuccessStoryStatus.Approved), SentOn(Noon));
        var waiting = await _shelf.PutAsync(Story, SentOn(Noon.AddDays(-2)));
        var otherMember = await _shelf.PutAsync(Story, Is(SuccessStoryStatus.Approved), SentOn(Noon.AddDays(-1)), (nameof(SuccessStory.UserId), Another));
        await _shelf.PutAsync(Story, Is(SuccessStoryStatus.Approved), (nameof(SuccessStory.GymId), Another));
        var stories = GetService<ISuccessStoryRepository>();

        (await stories.GetByUserAsync(Member, Gym)).Select(s => s.Id).Should().Equal(last.Id, waiting.Id, old.Id);
        (await stories.GetByStatusAsync(Gym, SuccessStoryStatus.Approved, take: 9)).Select(s => s.Id).Should().Equal(last.Id, otherMember.Id, old.Id);
        (await stories.GetByStatusAsync(Gym, SuccessStoryStatus.Approved, take: 1)).Select(s => s.Id).Should().Equal(last.Id);
        (await stories.GetByStatusAsync(Gym, SuccessStoryStatus.Pending, take: 9)).Select(s => s.Id).Should().Equal(waiting.Id);
    }

    [Fact]
    public async Task A_photo_leads_to_the_story_it_is_in_as_before_or_as_after()
    {
        var story = await _shelf.PutAsync(Story);
        await _shelf.PutAsync(Story);
        var stories = GetService<ISuccessStoryRepository>();

        foreach (var photo in new[] { story.BeforePhotoId, story.AfterPhotoId })
            (await stories.GetUsingPhotoAsync(photo)).Select(s => s.Id).Should().Equal(story.Id);
        (await stories.GetUsingPhotoAsync(Another)).Should().BeEmpty();
    }
}
