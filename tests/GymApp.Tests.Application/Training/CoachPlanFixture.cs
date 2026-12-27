using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Training.Application.Abstractions;
using GymApp.Modules.Training.Application.TrainingPlans;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.Repositories;
using GymApp.Modules.Training.Domain.ValueObjects;

namespace GymApp.Tests.Application.Training;

/// <summary>A gym with plans on, a coach and one client of theirs.</summary>
public abstract class CoachPlanFixture
{
    protected Guid Gym { get; } = Guid.NewGuid();
    protected Guid Coach { get; } = Guid.NewGuid();
    protected Guid Client { get; } = Guid.NewGuid();
    protected IFeatureFlagService Flags { get; } = Substitute.For<IFeatureFlagService>();
    private protected IPlanProgramUnlockRepository Unlocks { get; } = Substitute.For<IPlanProgramUnlockRepository>();
    private protected IPlanTemplateRepository Templates { get; } = Substitute.For<IPlanTemplateRepository>();
    private protected ITrainingPlanRepository Plans { get; } = Substitute.For<ITrainingPlanRepository>();
    protected IIntegrationEventPublisher Events { get; } = Substitute.For<IIntegrationEventPublisher>();
    private protected ITrainingUnitOfWork UnitOfWork { get; } = Substitute.For<ITrainingUnitOfWork>();
    private protected PlanAccess Access { get; }

    protected PlanActor AsCoach => new(Gym, Coach);
    protected PlanActor AsOtherCoach { get; }
    protected PlanActor AsManager { get; }

    protected CoachPlanFixture()
    {
        AsOtherCoach = new PlanActor(Gym, Guid.NewGuid());
        AsManager = new PlanActor(Gym, Guid.NewGuid(), IsGymManager: true);
        TurnOn(FeatureKeys.PtTrainingPlan);
        TurnOn(FeatureKeys.PtPlanAssignment);
        var assignments = Substitute.For<ITrainerAssignmentLookup>();
        assignments.GetClientsForTrainerAsync(Arg.Any<Guid>(), Gym, Arg.Any<CancellationToken>())
            .Returns(call => call.ArgAt<Guid>(0) == Coach ? new[] { Client } : Array.Empty<Guid>());
        Access = new PlanAccess(Flags, assignments, Unlocks);
    }

    protected void TurnOn(string flag, bool on = true) => Flags.IsEnabledAsync(Gym, flag, Arg.Any<CancellationToken>()).Returns(on);

    protected static PlanDocument Weeks(int weeks, int days = 1)
    {
        var squat = new PlanExercise { Name = "Squat", Sets = 3, Reps = "10" };
        return PlanDocument.Of(Enumerable.Range(1, weeks).Select(w => new PlanWeek
        {
            Week = w,
            Days = Enumerable.Range(1, days).Select(d => new PlanDay { Title = $"Day {d}", Exercises = [squat] }).ToList(),
        }));
    }

    protected static PlanContent Content(string name = "Full body", string? nameAr = "فول بادي") =>
        PlanContent.Create(new PlanContent { Name = name, NameAr = nameAr, Goal = PlanGoal.FatLoss, Document = Weeks(1) }).Value;

    protected TrainingPlan GivenPlan()
    {
        var plan = TrainingPlan.Assign(new PlanAssignment(Gym, Coach, Client, new DateOnly(2026, 12, 1), null), Content());
        Plans.GetByIdAsync(Gym, plan.Id, Arg.Any<CancellationToken>()).Returns(plan);
        Plans.GetActiveForTraineeAsync(Gym, Client, Arg.Any<CancellationToken>()).Returns(plan);
        Plans.ListForTraineeAsync(Gym, Client, Arg.Any<CancellationToken>()).Returns([plan]);
        return plan;
    }
}
