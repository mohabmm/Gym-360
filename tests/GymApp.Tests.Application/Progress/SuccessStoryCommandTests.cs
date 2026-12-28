using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.SuccessStories;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;
using GymApp.Modules.Progress.IntegrationEvents;

namespace GymApp.Tests.Application.Progress;

/// <summary>
/// A member shares before and after photos: what the gym sees of them, that staff look first, and
/// that they can take it back.
/// </summary>
public sealed class SuccessStoryCommandTests
{
    private static readonly DateTime Now = new(2026, 12, 20, 10, 0, 0, DateTimeKind.Utc);
    private static readonly DateOnly Before = new(2026, 9, 1);
    private static readonly DateOnly After = new(2026, 12, 1);

    private readonly Guid _member = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _gym = Guid.NewGuid();
    private readonly List<SuccessStory> _saved = [];
    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly ISuccessStoryRepository _stories = Substitute.For<ISuccessStoryRepository>();
    private readonly IProgressPhotoRepository _photos = Substitute.For<IProgressPhotoRepository>();
    private readonly IBodyMetricEntryRepository _metrics = Substitute.For<IBodyMetricEntryRepository>();
    private readonly IProgressGoalRepository _goals = Substitute.For<IProgressGoalRepository>();
    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();
    private readonly ITimeWithGymLookup _timeWithGym = Substitute.For<ITimeWithGymLookup>();
    private readonly IUserDisplayLookup _users = Substitute.For<IUserDisplayLookup>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly IProgressUnitOfWork _unitOfWork = Substitute.For<IProgressUnitOfWork>();
    private readonly IDateTimeProvider _clock = Substitute.For<IDateTimeProvider>();
    private readonly Guid _beforePhoto;
    private readonly Guid _afterPhoto;

    public SuccessStoryCommandTests()
    {
        _clock.UtcNow.Returns(Now);
        TheGymHasStories(on: true);
        StartedHere(Before.AddDays(-30), sessions: 20);
        _beforePhoto = PhotoOf(Before);
        _afterPhoto = PhotoOf(After);
        _assignments.GetAssignedTrainersAsync(_member, Arg.Any<IEnumerable<Guid>>(), Arg.Any<CancellationToken>())
            .Returns(new Dictionary<Guid, Guid> { [_gym] = _coach });
        _users.GetDisplayNamesAsync(Arg.Any<IEnumerable<Guid>>(), Arg.Any<CancellationToken>())
            .Returns(new Dictionary<Guid, UserDisplay> { [_member] = new(_member, "محمد علي حسن", null) });
        _metrics.GetByUserAsync(_member, _gym, Arg.Any<DateRange>(), Arg.Any<CancellationToken>()).Returns([]);
        _stories.AddAsync(Arg.Do<SuccessStory>(_saved.Add), Arg.Any<CancellationToken>());
        _stories.GetByUserAsync(_member, _gym, Arg.Any<CancellationToken>()).Returns(_ => _saved.ToList());
        _stories.GetByIdAsync(Arg.Any<Guid>(), Arg.Any<CancellationToken>()).Returns(call => _saved.Find(s => s.Id == call.Arg<Guid>()));
    }

    private void TheGymHasStories(bool on) =>
        _flags.IsEnabledAsync(_gym, FeatureKeys.PtSuccessStories, Arg.Any<CancellationToken>()).Returns(on);

    private void StartedHere(DateOnly day, int sessions) =>
        _timeWithGym.GetAsync(_gym, _member, Arg.Any<CancellationToken>()).Returns(new TimeWithGym(day, sessions));

    // He joined that day, trained once, and the gym showed «6 أسابيع تمرين» to everybody.
    [Fact]
    public async Task The_weeks_are_those_with_this_gym_and_the_staff_read_how_long_that_is()
    {
        StartedHere(After, sessions: 1);

        (await Share()).Value.Weeks.Should().Be(0, "the photo before is older than the membership");

        _stories.GetByStatusAsync(_gym, SuccessStoryStatus.Pending, Arg.Any<int>(), Arg.Any<CancellationToken>()).Returns(_saved);
        var toReview = await new GetPendingSuccessStoriesQueryHandler(_stories, _flags, _timeWithGym)
            .Handle(new GetPendingSuccessStoriesQuery(_gym), default);
        toReview.Value.Single().Should().Match<SuccessStoryDto>(s => s.WithGymSince == After && s.SessionsTaken == 1);
    }

    private Guid PhotoOf(DateOnly date)
    {
        var photo = ProgressPhoto.Create(_member, _gym, new ProgressPhotoDetails { PhotoUrl = "x", ThumbnailUrl = "x", Angle = PhotoAngle.Front, Date = date }).Value;
        photo.AttachFile("x.jpg");
        _photos.GetByIdAsync(photo.Id, Arg.Any<CancellationToken>()).Returns(photo);
        return photo.Id;
    }

    private void Weighed(params (DateOnly Date, decimal Kg)[] readings)
    {
        var entries = readings.Select(r => BodyMetricEntry.Create(new BodyMetricEntryDetails
        {
            UserId = _member, GymId = _gym, LoggedBy = _member, Date = r.Date, Source = MetricSource.SelfReported,
            Reading = new BodyMetricReading { Weight = r.Kg, WeightUnit = WeightUnit.Kg },
        }).Value).ToList();
        _metrics.GetByUserAsync(_member, _gym, Arg.Any<DateRange>(), Arg.Any<CancellationToken>()).Returns(entries);
    }

    private Task<Result<SuccessStoryDto>> Share(bool anonymous = false, Guid? after = null)
    {
        var builder = new StorySubmissionBuilder(_photos, new StoryFactsReader(_metrics, _goals, _assignments, _users), _timeWithGym, _clock);
        return new SubmitSuccessStoryCommandHandler(_stories, builder, _flags, _events, _unitOfWork)
            .Handle(new SubmitSuccessStoryCommand(_member, _gym, _beforePhoto, after ?? _afterPhoto, anonymous, "أوافق"), default);
    }

    private Task<Result<SuccessStoryDto>> Review(bool approve, Guid? atGym = null) =>
        new ModerateSuccessStoryCommandHandler(_stories, _flags, _clock, _events, _unitOfWork)
            .Handle(new ModerateSuccessStoryCommand(Guid.NewGuid(), atGym ?? _gym, _saved[0].Id, approve), default);

    private Task<Result> TakeBack(Guid by) =>
        new WithdrawSuccessStoryCommandHandler(_stories, _clock, _unitOfWork).Handle(new WithdrawSuccessStoryCommand(by, _gym, _saved[0].Id), default);

    [Fact]
    public async Task A_story_shows_a_short_name_and_waits_for_the_staff()
    {
        var story = (await Share()).Value;

        story.DisplayName.Should().Be("محمد ح.");
        await IsSavedAndWaiting(story);
    }

    // «محمود عبد الرحمن» was shown as «محمود ا.»: the first letter of "الرحمن", which says nothing.
    [Theory]
    [InlineData("محمود عبد الرحمن", "محمود ع.")]
    [InlineData("محمود عبدالرحمن", "محمود ع.")]
    [InlineData("سارة محمد أبو العلا", "سارة أ.")]
    [InlineData("محمد السيد", "محمد س.")]
    [InlineData("Ahmed Abdel Rahman", "Ahmed A.")]
    [InlineData("Ahmed El-Sayed", "Ahmed S.")]
    [InlineData("محمد ال", "محمد ا.")]
    [InlineData("عبد الرحمن", "عبد الرحمن")]
    [InlineData("عبد الرحمن حسن", "عبد الرحمن ح.")]
    [InlineData("منى", "منى")]
    public async Task The_short_name_starts_the_family_name_as_people_say_it(string fullName, string shown)
    {
        _users.GetDisplayNamesAsync(Arg.Any<IEnumerable<Guid>>(), Arg.Any<CancellationToken>())
            .Returns(new Dictionary<Guid, UserDisplay> { [_member] = new(_member, fullName, null) });

        (await Share()).Value.DisplayName.Should().Be(shown);
    }

    [Fact]
    public async Task A_member_can_share_without_a_name()
    {
        var story = (await Share(anonymous: true)).Value;

        story.DisplayName.Should().BeNull();
        await IsSavedAndWaiting(story);
    }

    private async Task IsSavedAndWaiting(SuccessStoryDto story)
    {
        (story.Status, story.Weeks).Should().Be(("Pending", 13));
        _saved.Single().TrainerId.Should().Be(_coach);
        _events.Received(1).Enqueue(Arg.Is<SuccessStorySubmittedIntegrationEvent>(e => e.MemberId == _member));
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // The nearest weigh-in within two weeks of each photo; without both, no number is shown.
    [Fact]
    public async Task The_weight_change_is_between_the_two_photos()
    {
        Weighed((Before.AddDays(-14), 95m), (Before.AddDays(-3), 92.5m), (After.AddDays(14), 84m));
        (await Share()).Value.WeightChangeKg.Should().Be(-8.5m);
        await TakeBack(_member);

        Weighed((Before, 92.5m), (After.AddDays(15), 84m));
        (await Share()).Value.WeightChangeKg.Should().BeNull();
    }

    // A phone that dates every photo with the day it was sent, or a wrong day: no made-up result.
    [Theory]
    [InlineData(0)]
    [InlineData(-10)]
    public async Task Photos_of_one_day_or_in_the_wrong_order_make_a_story_without_a_weight_change(int daysAfterBefore)
    {
        Weighed((Before.AddDays(-10), 95m), (Before, 92.5m));

        var story = await Share(after: PhotoOf(Before.AddDays(daysAfterBefore)));

        (story.Value.Status, story.Value.Weeks, story.Value.WeightChangeKg).Should().Be(("Pending", 0, null));
    }

    // Between photos a week apart, a weigh-in two weeks away says nothing about that week.
    [Fact]
    public async Task Close_photos_only_count_the_weigh_ins_beside_them()
    {
        var weekLater = PhotoOf(Before.AddDays(7));
        Weighed((Before.AddDays(-4), 95m), (Before.AddDays(11), 90m));
        (await Share(after: weekLater)).Value.WeightChangeKg.Should().BeNull();
        _saved.Clear();

        Weighed((Before.AddDays(-3), 92m), (Before.AddDays(10), 91m));
        (await Share(after: weekLater)).Value.WeightChangeKg.Should().Be(-1m);
        _saved.Clear();

        Weighed((Before.AddDays(-1), 92m), (Before, 91.8m), (Before.AddDays(1), 91.5m), (Before.AddDays(2), 90m));
        (await Share(after: PhotoOf(Before.AddDays(1)))).Value.WeightChangeKg.Should().Be(-0.3m);
    }

    [Fact]
    public async Task One_story_at_a_time_and_another_after_it_is_taken_back()
    {
        await Share();
        (await Share()).Error.Should().Be(ProgressErrors.StoryAlreadyShared);

        (await TakeBack(by: Guid.NewGuid())).Error.Should().Be(ProgressErrors.StoryNotFound);
        TheGymHasStories(on: false);
        (await TakeBack(by: _member)).IsSuccess.Should().BeTrue("consent can be taken back even with stories off");
        TheGymHasStories(on: true);
        StartedHere(Before.AddDays(-30), sessions: 20);

        _saved[0].Status.Should().Be(SuccessStoryStatus.Withdrawn);
        (await Share()).IsSuccess.Should().BeTrue();
    }

    [Theory]
    [InlineData(SuccessStoryStatus.Approved)]
    [InlineData(SuccessStoryStatus.Rejected)]
    public async Task The_staff_of_this_gym_decide_and_the_member_hears_only_a_yes(SuccessStoryStatus decision)
    {
        var approve = decision == SuccessStoryStatus.Approved;
        await Share();
        var otherGym = Guid.NewGuid();
        _flags.IsEnabledAsync(otherGym, FeatureKeys.PtSuccessStories, Arg.Any<CancellationToken>()).Returns(true);
        (await Review(approve, atGym: otherGym)).Error.Should().Be(ProgressErrors.StoryNotFound);

        (await Review(approve)).IsSuccess.Should().BeTrue();

        _saved[0].Status.Should().Be(decision);
        _events.Received(approve ? 1 : 0).Enqueue(Arg.Any<SuccessStoryApprovedIntegrationEvent>());
        await _unitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_missing_photo_or_a_gym_without_stories_shares_nothing()
    {
        (await Share(after: Guid.NewGuid())).Error.Should().Be(ProgressErrors.StoryPhotoNotFound);
        TheGymHasStories(on: false);
        (await Share()).IsFailure.Should().BeTrue();

        _saved.Should().BeEmpty();
    }

    private SuccessStory Approved(Guid by, Guid? coach = null, ProgressGoalType? goal = null)
    {
        var story = SuccessStory.Submit(new SuccessStorySubmission
        {
            UserId = by, GymId = _gym, TrainerId = coach, Goal = goal, ConsentText = "أوافق", NowUtc = Now,
            Before = new StoryPhoto(Guid.NewGuid(), by, Before, true), After = new StoryPhoto(Guid.NewGuid(), by, After, true),
        }).Value;
        story.Approve(Guid.NewGuid(), Now);
        return story;
    }

    [Fact]
    public async Task The_member_sees_his_coachs_clients_first_then_his_goal_and_never_himself()
    {
        _goals.FindAsync(_member, _gym, Arg.Any<CancellationToken>())
            .Returns(ProgressGoal.Create(_member, _gym, new ProgressGoalChoice(ProgressGoalType.LoseFat, null, _member)).Value);
        var other = Approved(Guid.NewGuid(), Guid.NewGuid(), ProgressGoalType.BuildMuscle);
        var sameGoal = Approved(Guid.NewGuid(), Guid.NewGuid(), ProgressGoalType.LoseFat);
        var sameCoach = Approved(Guid.NewGuid(), _coach, ProgressGoalType.BuildMuscle);
        _stories.GetByStatusAsync(_gym, SuccessStoryStatus.Approved, Arg.Any<int>(), Arg.Any<CancellationToken>())
            .Returns([other, sameGoal, Approved(_member, _coach, ProgressGoalType.LoseFat), sameCoach]);

        var feed = await new GetSuccessStoriesFeedQueryHandler(_stories, _goals, _assignments, _flags)
            .Handle(new GetSuccessStoriesFeedQuery(_member, _gym), default);

        feed.Value.Select(s => s.Id).Should().Equal(sameCoach.Id, sameGoal.Id, other.Id);
    }
}
