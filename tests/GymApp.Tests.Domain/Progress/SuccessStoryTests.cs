using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Tests.Domain.Progress;

/// <summary>pt.success_stories: two different uploaded photos of their own, consent, review, withdraw.</summary>
public sealed class SuccessStoryTests
{
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid Staff = Guid.NewGuid();
    private static readonly DateTime Now = new(2026, 12, 9, 10, 0, 0, DateTimeKind.Utc);
    private static readonly DateOnly Day1 = new(2026, 9, 1);

    private static SuccessStorySubmission Submission(StoryPhoto? before = null, StoryPhoto? after = null, string consent = "أوافق") => new()
    {
        UserId = Member,
        GymId = Guid.NewGuid(),
        Goal = ProgressGoalType.LoseFat,
        Before = before ?? new StoryPhoto(Guid.NewGuid(), Member, Day1, true),
        After = after ?? new StoryPhoto(Guid.NewGuid(), Member, Day1.AddDays(84), true),
        WithGymSince = Day1.AddDays(-7),
        WeightChangeKg = -9m,
        DisplayName = "  Mohamed A. ",
        ConsentText = consent,
        NowUtc = Now,
    };

    [Fact]
    public void A_story_from_own_photos_12_weeks_apart_waits_for_review()
    {
        var story = SuccessStory.Submit(Submission()).Value;

        story.Status.Should().Be(SuccessStoryStatus.Pending);
        story.Weeks.Should().Be(12);
        story.WeightChangeKg.Should().Be(-9m);
        story.DisplayName.Should().Be("Mohamed A.");
        story.ConsentGrantedAt.Should().Be(Now);
        story.IsLive.Should().BeTrue();
    }

    [Fact]
    public void Photos_must_be_two_different_uploaded_files_of_the_member()
    {
        var before = new StoryPhoto(Guid.NewGuid(), Member, Day1, true);

        SuccessStory.Submit(Submission(before, after: before with { Id = Guid.NewGuid(), UserId = Guid.NewGuid() }))
            .Error.Should().Be(ProgressErrors.StoryPhotoNotFound);
        SuccessStory.Submit(Submission(before with { HasFile = false })).Error.Should().Be(ProgressErrors.StoryPhotoNotFound);
        SuccessStory.Submit(Submission(before, after: before)).Error.Should().Be(ProgressErrors.StoryPhotoNotFound);
    }

    // The member says which is before and which is after: the days only give the number of weeks,
    // the nearest one, so 13 days never read as a result reached "in one week".
    [Theory]
    [InlineData(28, 4)]
    [InlineData(27, 4)]
    [InlineData(24, 3)]
    [InlineData(13, 2)]
    [InlineData(6, 1)]
    [InlineData(3, 0)]
    [InlineData(0, 0)]
    [InlineData(-40, 0)]
    public void Any_two_photos_make_a_story_whatever_their_days(int daysLater, int weeks)
    {
        var story = SuccessStory.Submit(Submission(after: new StoryPhoto(Guid.NewGuid(), Member, Day1.AddDays(daysLater), true)));

        story.IsSuccess.Should().BeTrue();
        story.Value.Weeks.Should().Be(weeks);
    }

    [Fact]
    public void A_long_name_is_shortened()
    {
        var story = SuccessStory.Submit(Submission() with { DisplayName = new string('م', 60) }).Value;

        story.DisplayName.Should().Be(new string('م', SuccessStory.MaxNameLength));
    }

    [Fact]
    public void Consent_is_required()
    {
        SuccessStory.Submit(Submission(consent: new string('x', SuccessStory.MaxConsentLength))).IsSuccess.Should().BeTrue();
        SuccessStory.Submit(Submission(consent: new string('x', SuccessStory.MaxConsentLength + 1)))
            .Error.Should().Be(ProgressErrors.StoryConsentRequired);
        SuccessStory.Submit(Submission(consent: "  ")).Error.Should().Be(ProgressErrors.StoryConsentRequired);
    }

    [Fact]
    public void Staff_approve_or_reject_only_once_and_withdrawing_hides_it_for_good()
    {
        var story = SuccessStory.Submit(Submission()).Value;

        story.Approve(Staff, Now).IsSuccess.Should().BeTrue();
        story.ModeratedBy.Should().Be(Staff);
        story.Reject(Staff, Now).Error.Should().Be(ProgressErrors.StoryNotPending);

        story.Withdraw(Now.AddDays(1));
        story.Status.Should().Be(SuccessStoryStatus.Withdrawn);
        story.WithdrawnAt.Should().Be(Now.AddDays(1));
        story.IsLive.Should().BeFalse();
        story.Approve(Staff, Now).IsFailure.Should().BeTrue();
    }
}
