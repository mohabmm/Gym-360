using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gamification.Application.Abstractions;
using GymApp.Modules.Gamification.Application.Commands.ModerateTestimonial;
using GymApp.Modules.Gamification.Application.Commands.ToggleLeaderboardOptOut;
using GymApp.Modules.Gamification.Application.Queries.GetMemberLeaderboard;
using GymApp.Modules.Gamification.Domain.Entities;
using GymApp.Modules.Gamification.Domain.Enums;
using GymApp.Modules.Gamification.Domain.Errors;
using GymApp.Modules.Gamification.Domain.Repositories;
using GymApp.Modules.Gamification.Domain.ValueObjects;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Tests.Application.Gamification;

/// <summary>What other people in the gym get to see: approved comments, and only members who agreed to be ranked.</summary>
public sealed class TestimonialAndLeaderboardTests
{
    private readonly Guid _gym = Guid.NewGuid();
    private readonly IGamificationUnitOfWork _unitOfWork = Substitute.For<IGamificationUnitOfWork>();

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task The_manager_decides_on_a_comment_and_it_is_saved(bool approve)
    {
        var (profiles, profile, comment) = ProfileWithComment();

        (await Moderate(profiles, profile, comment.Id, approve)).IsSuccess.Should().BeTrue();

        comment.IsApproved.Should().Be(approve);
        comment.ModeratedBy.Should().NotBeNull();
        profiles.Received(1).Update(profile);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_comment_that_is_not_on_this_coach_is_not_found()
    {
        var (profiles, profile, _) = ProfileWithComment();

        (await Moderate(profiles, profile, Guid.NewGuid(), approve: true)).Error.Should().Be(GamificationErrors.TestimonialNotFound);

        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    private (ITrainerPublicProfileRepository Profiles, TrainerPublicProfile Profile, Testimonial Comment) ProfileWithComment()
    {
        var profile = TrainerPublicProfile.Create(Guid.NewGuid(), _gym).Value;
        var profiles = Substitute.For<ITrainerPublicProfileRepository>();
        profiles.GetByTrainerAndGymAsync(profile.TrainerId, _gym, Arg.Any<CancellationToken>()).Returns(profile);
        return (profiles, profile, profile.AddTestimonial("Best coach", approved: false));
    }

    private Task<Result> Moderate(ITrainerPublicProfileRepository profiles, TrainerPublicProfile profile, Guid comment, bool approve)
    {
        var plan = Substitute.For<IGymPlanService>();
        plan.IsFeatureEnabledAsync(_gym, "testimonial_moderation", Arg.Any<CancellationToken>()).Returns(true);
        return new ModerateTestimonialCommandHandler(profiles, plan, _unitOfWork).Handle(
            new ModerateTestimonialCommand(comment, profile.TrainerId, _gym, approve, Guid.NewGuid()), default);
    }

    [Fact]
    public async Task A_member_leaves_the_leaderboard_with_the_first_tap_and_comes_back_with_the_second()
    {
        var member = Guid.NewGuid();
        var optOuts = Substitute.For<ILeaderboardOptOutRepository>();
        LeaderboardOptOut? saved = null;
        await optOuts.AddAsync(Arg.Do<LeaderboardOptOut>(o => saved = o), Arg.Any<CancellationToken>());
        var toggle = new ToggleLeaderboardOptOutCommandHandler(optOuts, _unitOfWork);

        await toggle.Handle(new ToggleLeaderboardOptOutCommand(member, _gym), default);
        saved!.ShowOnLeaderboard.Should().BeFalse();

        optOuts.GetByUserAndGymAsync(member, _gym, Arg.Any<CancellationToken>()).Returns(saved);
        await toggle.Handle(new ToggleLeaderboardOptOutCommand(member, _gym), default);
        saved.ShowOnLeaderboard.Should().BeTrue();
        await _unitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Members_who_opted_out_are_counted_but_never_named()
    {
        Guid first = Guid.NewGuid(), second = Guid.NewGuid(), hidden = Guid.NewGuid();
        var board = MemberLeaderboard.Create(_gym, LeaderboardPeriod.Create(12, 2026), LeaderboardType.Attendance).Value;
        board.AddEntry(new LeaderboardEntryDetails { MemberId = second, Rank = 3, Score = 9, IsOptedIn = true });
        board.AddEntry(new LeaderboardEntryDetails { MemberId = hidden, Rank = 2, Score = 11, IsOptedIn = false });
        board.AddEntry(new LeaderboardEntryDetails { MemberId = first, Rank = 1, Score = 14, IsOptedIn = true });
        var boards = Substitute.For<IMemberLeaderboardRepository>();
        boards.GetByGymAndTypeAsync(_gym, LeaderboardType.Attendance, LeaderboardPeriod.Create(12, 2026), Arg.Any<CancellationToken>()).Returns(board);
        var users = Substitute.For<IUserDisplayLookup>();
        users.GetDisplayNamesAsync(Arg.Any<IReadOnlyCollection<Guid>>(), Arg.Any<CancellationToken>()).Returns(new Dictionary<Guid, UserDisplay>());

        var result = (await new GetMemberLeaderboardQueryHandler(boards, users)
            .Handle(new GetMemberLeaderboardQuery(_gym, "attendance", 12, 2026, second), default)).Value;

        result.Entries.Select(e => e.MemberId).Should().Equal(first, second);
        result.OptedOutCount.Should().Be(1);
        result.MyPosition!.Position.Should().Be(3);
        result.Entries[0].ScoreLabel.Should().Be("14 sessions");
    }
}
