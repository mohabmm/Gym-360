using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Domain;
using GymApp.Modules.Training.Application.TrainingPlans;
using GymApp.Modules.Training.Application.TrainingPlans.Plans;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.Errors;
using GymApp.Modules.Training.Domain.Repositories;
using GymApp.Modules.Training.Domain.ValueObjects;
using GymApp.Modules.Training.IntegrationEvents;

namespace GymApp.Tests.Application.Training;

/// <summary>A coach gives a client a plan: whose client, how long a plan may be, and what happens to the old one.</summary>
public sealed class GivePlanTests : CoachPlanFixture
{
    public GivePlanTests() =>
        UnitOfWork.InTransactionAsync(Arg.Any<Func<CancellationToken, Task<bool>>>(), Arg.Any<CancellationToken>())
            .Returns(call => call.Arg<Func<CancellationToken, Task<bool>>>()(default));

    private Task<Result<TrainingPlanDto>> Give(PlanActor by, PlanDocument document, PlanLength? length = null, Guid? template = null) =>
        new AssignTrainingPlanCommandHandler(Access, Templates, Plans, Events, UnitOfWork).Handle(
            new AssignTrainingPlanCommand(by, Client, new DateOnly(2026, 12, 31), template, new PlanContentInput("Plan", null, "FatLoss", null, document), length), default);

    private async Task<string?> LimitOf(PlanDocument document, PlanLength? length = null)
    {
        var given = await Give(AsCoach, document, length);
        return given.IsSuccess ? given.Value.Summary.Limit : null;
    }

    [Fact]
    public async Task The_new_plan_replaces_the_old_one_and_the_client_is_told()
    {
        var old = GivenPlan();

        var given = (await Give(AsCoach, Weeks(1))).Value.Summary;

        old.Status.Should().Be(TrainingPlanStatus.Replaced);
        (given.TraineeId, given.TrainerId, given.EndsOn).Should().Be((Client, Coach, new DateOnly(2027, 1, 6)));
        await Plans.Received(1).AddAsync(Arg.Is<TrainingPlan>(p => p.Id == given.Id), Arg.Any<CancellationToken>());
        Events.Received(1).Enqueue(Arg.Is<TrainingPlanAssignedIntegrationEvent>(e => e.TraineeId == Client));
        await UnitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Someone_elses_client_gets_nothing() =>
        (await Give(AsOtherCoach, Weeks(1))).Error.Should().Be(TrainingPlanErrors.PlanForbidden);

    [Fact]
    public async Task A_plan_is_copied_from_a_template_the_coach_can_see()
    {
        Task<Result<TrainingPlanDto>> GiveFrom(PlanTemplate template)
        {
            Templates.GetByIdAsync(Gym, template.Id, Arg.Any<CancellationToken>()).Returns(template);
            return new AssignTrainingPlanCommandHandler(Access, Templates, Plans, Events, UnitOfWork).Handle(
                new AssignTrainingPlanCommand(AsCoach, Client, new DateOnly(2026, 12, 31), template.Id, Content: null), default);
        }

        (await GiveFrom(PlanTemplate.CreateForGym(AsManager.AsTemplateUser, Content()))).Value.Summary.Name.Should().Be("Full body");
        (await GiveFrom(PlanTemplate.CreateForCoach(AsOtherCoach.AsTemplateUser, Content()))).Error.Should().Be(TrainingPlanErrors.TemplateNotFound);
    }

    [Theory]
    [InlineData(FeatureKeys.PtTrainingPlan)]
    [InlineData(FeatureKeys.PtPlanAssignment)]
    public async Task A_gym_that_switched_plans_off_gives_none(string flag)
    {
        TurnOn(flag, on: false);

        (await Give(AsCoach, Weeks(1))).IsFailure.Should().BeTrue();
        await Plans.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }

    [Fact]
    public async Task A_plan_is_one_week_until_the_gym_switches_on_another_length()
    {
        (await LimitOf(Weeks(1))).Should().Be("WeekPlan");
        (await LimitOf(Weeks(2))).Should().BeNull("two weeks do not fit in one");
        (await LimitOf(Weeks(4), PlanLength.FourWeeks)).Should().BeNull("four weeks are off");

        TurnOn(FeatureKeys.PtPlanFourWeeks);
        TurnOn(FeatureKeys.PtPlanThreeDays);

        (await LimitOf(Weeks(4), PlanLength.FourWeeks)).Should().Be("FourWeekPlan");
        (await LimitOf(Weeks(1, days: 3), PlanLength.ThreeDays)).Should().Be("ThreeDayPlan");
        (await LimitOf(Weeks(1, days: 4), PlanLength.ThreeDays)).Should().BeNull("four days do not fit in three");
    }

    [Fact]
    public async Task A_first_plan_is_three_days_and_the_desks_unlock_is_used_up_by_one_longer_plan()
    {
        TurnOn(FeatureKeys.PtStarterPlan);
        (await LimitOf(Weeks(1, days: 3))).Should().Be("Starter");
        (await LimitOf(Weeks(1, days: 4))).Should().BeNull();

        var pair = new CoachTrainee(Gym, Coach, Client);
        var unlock = PlanProgramUnlock.Grant(pair, UnlockLength.ThirtyDays, by: Guid.NewGuid());
        Unlocks.GetAsync(pair, Arg.Any<CancellationToken>()).Returns(unlock);
        Unlocks.GetOpenLengthAsync(pair, Arg.Any<CancellationToken>()).Returns(_ => unlock.IsUnlocked ? unlock.Length : null);

        (await LimitOf(Weeks(4))).Should().Be("ThirtyDays");
        (await LimitOf(Weeks(4))).Should().BeNull("the unlock was for one plan");
    }

    [Fact]
    public async Task The_client_his_coach_and_a_manager_read_the_plan_and_no_one_else()
    {
        var plan = GivenPlan();
        async Task<bool> Reads(PlanActor who) =>
            (await new TrainingPlanQueryHandler(Access, Plans).Handle(new GetTrainingPlanQuery(who, plan.Id), default)).IsSuccess;

        (await Reads(new PlanActor(Gym, Client))).Should().BeTrue();
        (await Reads(AsCoach)).Should().BeTrue();
        (await Reads(AsManager)).Should().BeTrue();
        (await Reads(AsOtherCoach)).Should().BeFalse();
    }

    [Fact]
    public async Task An_edit_reaches_the_client_and_an_old_copy_does_not_overwrite_a_newer_one()
    {
        var plan = GivenPlan();
        Task<Result<TrainingPlanDto>> Edit(PlanActor by, int seen) =>
            new UpdateTrainingPlanCommandHandler(Access, Plans, Events, UnitOfWork).Handle(
                new UpdateTrainingPlanCommand(by, plan.Id, seen, new PlanContentInput("Plan B", null, "FatLoss", null, Weeks(1))), default);

        (await Edit(AsOtherCoach, seen: 1)).Error.Should().Be(TrainingPlanErrors.PlanForbidden);
        (await Edit(AsCoach, seen: 1)).Value.Summary.Name.Should().Be("Plan B");
        (await Edit(AsCoach, seen: 1)).Error.Should().Be(TrainingPlanErrors.VersionConflict);

        Events.Received(1).Enqueue(Arg.Is<TrainingPlanUpdatedIntegrationEvent>(e => e.TraineeId == Client));
        await UnitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }
}
