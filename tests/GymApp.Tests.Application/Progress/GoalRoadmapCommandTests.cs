using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.Commands.SetProgressGoal;
using GymApp.Modules.Progress.Application.DomainEventHandlers;
using GymApp.Modules.Progress.Application.DTOs;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.DomainEvents;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.IntegrationEvents;

namespace GymApp.Tests.Application.Progress;

/// <summary>
/// pt.goal_roadmap: the member picks the occasion he trains for, the coach says how many kilos to
/// expect by then. "Now" is 15 March 2027, 00:30 in Cairo (still the 14th in UTC).
/// </summary>
public sealed class GoalRoadmapCommandTests
{
    private static readonly GoalRoadmapInput Wedding = new("Wedding", new DateOnly(2027, 6, 1), "Sister's wedding", null, null);

    private readonly Guid _member = Guid.NewGuid();
    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly ProgressGoal _goal;

    private readonly IProgressGoalRepository _goals = Substitute.For<IProgressGoalRepository>();
    private readonly IProgressUnitOfWork _unitOfWork = Substitute.For<IProgressUnitOfWork>();
    private readonly IGymPlanService _plan = Substitute.For<IGymPlanService>();
    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();
    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly IDateTimeProvider _clock = Substitute.For<IDateTimeProvider>();

    public GoalRoadmapCommandTests()
    {
        _goal = ProgressGoal.Create(_member, _gym, new ProgressGoalChoice(ProgressGoalType.LoseFat, 80m, _coach)).Value;
        _goals.GetAsync(_member, _gym, Arg.Any<CancellationToken>()).Returns(_goal);
        _plan.IsFeatureEnabledAsync(_gym, "progress_tracking", Arg.Any<CancellationToken>()).Returns(true);
        _assignments.GetClientsForTrainerAsync(_coach, _gym, Arg.Any<CancellationToken>()).Returns(new List<Guid> { _member });
        _flags.IsEnabledAsync(_gym, FeatureKeys.PtGoalRoadmap, Arg.Any<CancellationToken>()).Returns(true);
        _clock.UtcNow.Returns(new DateTime(2027, 3, 14, 22, 30, 0, DateTimeKind.Utc));
    }

    private Task<Result<ProgressGoalDto>> Save(GoalRoadmapInput? roadmap, Guid? coach = null, decimal target = 80m) =>
        new SetProgressGoalCommandHandler(_goals, _unitOfWork, _plan, _assignments, new GoalRoadmapWriter(_flags, _clock))
            .Handle(new SetProgressGoalCommand(_member, _gym, coach, "LoseFat", target, roadmap), default);

    private async Task ShouldBeRefused(Task<Result<ProgressGoalDto>> save, Error error)
    {
        (await save).Error.Should().Be(error);
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task The_member_picks_an_occasion_and_the_coach_adds_the_kilos()
    {
        await Save(Wedding);
        var result = await Save(Wedding with { ExpectedMinKg = 5m, ExpectedMaxKg = 8m }, _coach);

        result.Value.Should().BeEquivalentTo(new
        {
            EventType = "Wedding", EventDate = new DateOnly(2027, 6, 1), EventLabel = "Sister's wedding",
            ExpectedMinKg = 5m, ExpectedMaxKg = 8m, ExpectedSetBy = _coach,
        });
        await _unitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_member_changing_the_occasion_does_not_wipe_what_the_coach_expects()
    {
        await Save(Wedding with { ExpectedMinKg = 5m, ExpectedMaxKg = 8m }, _coach);

        await Save(Wedding with { EventType = "Summer" });

        _goal.EventType.Should().Be(GoalEventType.Summer);
        _goal.ExpectedMaxKg.Should().Be(8m);
    }

    // The app re-worded "5 to 8 kg in 11 weeks" as "in 3 weeks", in the coach's name.
    [Fact]
    public async Task What_the_coach_expects_stays_about_the_goal_and_date_the_coach_saw()
    {
        await Save(Wedding with { ExpectedMinKg = 5m, ExpectedMaxKg = 8m }, _coach);

        var changed = await Save(Wedding with { EventDate = new DateOnly(2027, 4, 5) });

        changed.Value.Should().BeEquivalentTo(new
        {
            EventDate = new DateOnly(2027, 4, 5), ExpectedForDate = new DateOnly(2027, 6, 1), ExpectedForGoal = "LoseFat",
        });
        changed.Value.ExpectedSetAt.Should().NotBeNull();
    }

    [Fact]
    public async Task The_coach_hears_of_a_change_the_member_made_and_of_nothing_else()
    {
        await Save(Wedding, _coach);
        await Save(Wedding);
        _goal.GetDomainEvents().Should().BeEmpty("nothing changed, or the coach changed it");

        await Save(Wedding with { EventDate = new DateOnly(2027, 4, 5) });

        _goal.GetDomainEvents().Should().ContainSingle().Which.Should().Be(new MemberChangedGoalDomainEvent(_member, _gym));
    }

    [Fact]
    public async Task The_news_goes_to_the_coach_they_train_with_and_is_saved()
    {
        var news = Substitute.For<IIntegrationEventPublisher>();
        _assignments.GetAssignedTrainersAsync(_member, Arg.Any<IEnumerable<Guid>>(), Arg.Any<CancellationToken>())
            .Returns(new Dictionary<Guid, Guid> { [_gym] = _coach });

        await new MemberChangedGoalDomainEventHandler(_assignments, news, _unitOfWork).Handle(new MemberChangedGoalDomainEvent(_member, _gym), default);

        news.Received(1).Enqueue(new MemberChangedGoalIntegrationEvent(_gym, _member, _coach));
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Changing_only_the_target_keeps_the_occasion_and_no_occasion_clears_it()
    {
        await Save(Wedding);

        await Save(roadmap: null, target: 78m);
        _goal.EventDate.Should().Be(new DateOnly(2027, 6, 1));

        await Save(new GoalRoadmapInput(null, null, null, null, null));
        _goal.EventDate.Should().BeNull();
    }

    [Fact]
    public async Task Only_the_coach_says_how_many_kilos() =>
        await ShouldBeRefused(Save(Wedding with { ExpectedMinKg = 5m, ExpectedMaxKg = 8m }), ProgressErrors.ExpectedChangeCoachOnly);

    [Fact]
    public async Task Half_a_range_is_refused() =>
        await ShouldBeRefused(Save(Wedding with { ExpectedMinKg = 5m }, _coach), ProgressErrors.InvalidExpectedChange);

    // On the gym's calendar the 15th is today, not a day to train toward; the UTC date let it in.
    [Theory]
    [InlineData("2027-03-15", false)]
    [InlineData("2027-03-16", true)]
    public async Task The_occasion_is_after_today_on_the_gyms_calendar(string date, bool allowed) =>
        (await Save(Wedding with { EventDate = DateOnly.Parse(date) })).IsSuccess.Should().Be(allowed);

    [Fact]
    public async Task An_occasion_needs_a_known_type_and_a_date()
    {
        await ShouldBeRefused(Save(Wedding with { EventType = "Party" }), ProgressErrors.InvalidGoalEvent);
        await ShouldBeRefused(Save(Wedding with { EventDate = null }), ProgressErrors.InvalidGoalEventDate);
    }

    [Fact]
    public async Task With_the_feature_off_an_occasion_is_refused_but_the_goal_still_works()
    {
        _flags.IsEnabledAsync(_gym, FeatureKeys.PtGoalRoadmap, Arg.Any<CancellationToken>()).Returns(false);

        await ShouldBeRefused(Save(Wedding), FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtGoalRoadmap));
        (await Save(roadmap: null)).IsSuccess.Should().BeTrue();
    }

    [Fact]
    public async Task A_wrong_target_on_an_existing_goal_is_refused_and_not_saved()
    {
        await ShouldBeRefused(Save(roadmap: null, _coach, target: 501m), ProgressErrors.InvalidTargetWeight);
        _goal.TargetWeight.Should().Be(80m);
    }
}
