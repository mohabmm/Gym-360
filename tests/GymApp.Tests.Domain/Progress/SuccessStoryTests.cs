using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Tests.Domain.Progress;

/// <summary>pt.success_stories: own uploaded photos ≥ 4 weeks apart, consent, review, withdraw.</summary>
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
    public void Photos_must_be_own_uploaded_files_and_at_least_4_weeks_apart()
    {
        SuccessStory.Submit(Submission(after: new StoryPhoto(Guid.NewGuid(), Guid.NewGuid(), Day1.AddDays(60), true)))
            .Error.Should().Be(ProgressErrors.StoryPhotoNotFound);
        SuccessStory.Submit(Submission(before: new StoryPhoto(Guid.NewGuid(), Member, Day1, false)))
            .Error.Should().Be(ProgressErrors.StoryPhotoNotFound);
        SuccessStory.Submit(Submission(after: new StoryPhoto(Guid.NewGuid(), Member, Day1.AddDays(27), true)))
            .Error.Should().Be(ProgressErrors.StoryPhotosTooClose);
        SuccessStory.Submit(Submission(after: new StoryPhoto(Guid.NewGuid(), Member, Day1.AddDays(-40), true)))
            .Error.Should().Be(ProgressErrors.StoryPhotosTooClose);
    }

    [Fact]
    public void Exactly_four_weeks_apart_is_enough_and_a_long_name_is_shortened()
    {
        var fourWeeks = Submission(after: new StoryPhoto(Guid.NewGuid(), Member, Day1.AddDays(28), true)) with { DisplayName = new string('م', 60) };

        var story = SuccessStory.Submit(fourWeeks).Value;

        story.Weeks.Should().Be(4);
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
