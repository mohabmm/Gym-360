using GymApp.Modules.Gamification.Domain.Entities;
using GymApp.Modules.Gamification.Domain.Errors;
using GymApp.Modules.Gamification.Domain.ValueObjects;

namespace GymApp.Tests.Domain.Gamification;

/// <summary>A member rates a coach 1 to 5 stars; words wait for the gym before anyone sees them.</summary>
public sealed class TrainerRatingTests
{
    [Theory]
    [InlineData(0, false)]
    [InlineData(1, true)]
    [InlineData(5, true)]
    [InlineData(6, false)]
    public void One_to_five_stars_only(int stars, bool accepted)
    {
        var rating = TrainerRating.Create(new TrainerRatingDetails
        {
            GymId = Guid.NewGuid(), TrainerId = Guid.NewGuid(), ClientId = Guid.NewGuid(), SessionId = Guid.NewGuid(), Stars = stars, Comment = null,
        });

        rating.IsSuccess.Should().Be(accepted);
        if (accepted)
            rating.Value.Stars.Should().Be(stars);
        else
            rating.Error.Should().Be(GamificationErrors.InvalidStarRating);
    }

    [Fact]
    public void The_gym_can_approve_a_comment_and_take_it_down_again()
    {
        var profile = TrainerPublicProfile.Create(Guid.NewGuid(), Guid.NewGuid()).Value;
        var comment = profile.AddTestimonial("Best coach", approved: false);
        var manager = Guid.NewGuid();

        profile.Testimonials.Should().ContainSingle().Which.CommentText.Should().Be("Best coach");
        comment.IsApproved.Should().BeFalse();
        comment.ModeratedBy.Should().BeNull();

        comment.Approve(manager);
        comment.IsApproved.Should().BeTrue();
        comment.ModeratedBy.Should().Be(manager);

        comment.Reject(manager);
        comment.IsApproved.Should().BeFalse();
    }
}
