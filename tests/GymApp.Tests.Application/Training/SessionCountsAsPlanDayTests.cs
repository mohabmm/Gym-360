using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Scheduling.IntegrationEvents;
using GymApp.Modules.Training.Application.Abstractions;
using GymApp.Modules.Training.Application.TrainingPlans.Challenge;
using GymApp.Modules.Training.Application.TrainingPlans.Workouts;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.Repositories;
using GymApp.Modules.Training.Domain.ValueObjects;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Application.Training;

/// <summary>
/// The coach logs a session against a day of the member's plan: it counts once as that workout,
/// and stops counting when the desk gives the session back.
/// </summary>
public sealed class SessionCountsAsPlanDayTests
{
    private static readonly DateOnly NewYearsEve = new(2026, 12, 31);

    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();
    private readonly TrainingPlan _plan;
    private readonly List<PlanWorkoutCompletion> _counted = [];
    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly ITrainingPlanRepository _plans = Substitute.For<ITrainingPlanRepository>();
    private readonly IPlanCompletionRepository _completions = Substitute.For<IPlanCompletionRepository>();

    public SessionCountsAsPlanDayTests()
    {
        var squat = new PlanExercise { Name = "Squat", Sets = 3, Reps = "10" };
        _plan = TrainingPlan.Assign(
            new PlanAssignment(_gym, _coach, _member, NewYearsEve, null),
            PlanContent.Create(new PlanContent
            {
                Name = "Starter", Goal = PlanGoal.GeneralFitness,
                Document = PlanDocument.Of([new PlanWeek { Week = 1, Days = [new PlanDay { Title = "Day A", Exercises = [squat] }, new PlanDay { Title = "Day B", Exercises = [squat] }] }]),
            }).Value);
        _flags.IsEnabledAsync(_gym, FeatureKeys.PtTrainingPlan, Arg.Any<CancellationToken>()).Returns(true);
        _plans.GetByIdAsync(_gym, _plan.Id, Arg.Any<CancellationToken>()).Returns(_plan);
        _completions.ListForPlanAsync(_gym, _plan.Id, Arg.Any<CancellationToken>()).Returns(_ => _counted.ToList());
        _completions.TryAddAsync(Arg.Do<PlanWorkoutCompletion>(_counted.Add), Arg.Any<CancellationToken>()).Returns(true);
    }

    private string KeyOf(int day) => PlanCursor.Slots(_plan.Document)[day].Day.Key;

    private Task SessionDone(Guid member, string? dayKey, Guid? session = null)
    {
        var challenge = new ChallengeEvaluator(
            _flags, Substitute.For<IChallengeAwardRepository>(),
            new ChallengeProgressReader(Substitute.For<IGymMemberJoinDateLookup>(), Substitute.For<ITrainingPlanSettingsRepository>(), _plans, _completions),
            Substitute.For<IIntegrationEventPublisher>(), NullLogger<ChallengeEvaluator>.Instance);
        var link = dayKey is null ? null : new PlanDayLink(_plan.Id, dayKey, NewYearsEve);
        return new SessionPlanDayHandler(_flags, _plans, _completions, challenge, NullLogger<SessionPlanDayHandler>.Instance)
            .Handle(new SessionCompletedIntegrationEvent(session ?? Guid.NewGuid(), _coach, member, _gym, link), default);
    }

    [Fact]
    public async Task The_session_is_that_days_workout()
    {
        var session = Guid.NewGuid();

        await SessionDone(_member, KeyOf(1), session);

        _counted.Single().Should().BeEquivalentTo(new
        {
            TraineeId = _member, SessionId = session, DayTitle = "Day B", CompletedOn = NewYearsEve, Source = PlanCompletionSource.CoachSession, IsVoided = false,
        });
    }

    [Fact]
    public async Task The_same_day_is_counted_once_until_the_desk_gives_the_session_back()
    {
        await SessionDone(_member, KeyOf(0));
        await SessionDone(_member, KeyOf(0));
        _counted.Should().ContainSingle();

        _counted[0].Void();
        await SessionDone(_member, KeyOf(0));
        _counted.Should().HaveCount(2);
    }

    [Fact]
    public async Task A_session_with_no_plan_day_or_another_members_plan_counts_nothing()
    {
        await SessionDone(_member, dayKey: null);
        await SessionDone(Guid.NewGuid(), KeyOf(0));
        await SessionDone(_member, "a-day-the-coach-deleted");

        _counted.Should().BeEmpty();
    }

    [Fact]
    public async Task A_session_given_back_stops_counting_and_is_saved()
    {
        var session = Guid.NewGuid();
        await SessionDone(_member, KeyOf(0), session);
        _completions.ListForSessionAsync(_gym, session, Arg.Any<CancellationToken>()).Returns(_counted);
        var unitOfWork = Substitute.For<ITrainingUnitOfWork>();

        await new SessionReversedPlanDayHandler(_completions, unitOfWork)
            .Handle(new SessionReversedIntegrationEvent(session, _coach, _member, _gym), default);

        _counted.Single().IsVoided.Should().BeTrue();
        await unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }
}
