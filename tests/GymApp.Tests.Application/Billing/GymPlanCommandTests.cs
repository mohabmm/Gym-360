using GymApp.Common.Application.Abstractions;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Commands.GymSubscriptions;
using GymApp.Modules.Billing.Application.Commands.MembershipPlans;
using GymApp.Modules.Billing.Application.Commands.Plans;
using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Gyms.IntegrationEvents;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// The plan a gym pays us for (which switches its features), the prices of our plans, and the
/// membership plans the gym sells to its members.
/// </summary>
public class GymPlanCommandTests
{
    private static readonly Guid Gym = Guid.NewGuid();

    private readonly IGymSubscriptionRepository _subscriptions = Substitute.For<IGymSubscriptionRepository>();
    private readonly ISubscriptionPlanRepository _plans = Substitute.For<ISubscriptionPlanRepository>();
    private readonly IPlanChangeLogRepository _changeLog = Substitute.For<IPlanChangeLogRepository>();
    private readonly IBillingUnitOfWork _unitOfWork = Substitute.For<IBillingUnitOfWork>();

    private SubscriptionPlan Plan(string code)
    {
        var plan = SubscriptionPlan.Create(new SubscriptionPlanDetails
        {
            Code = code,
            Name = code,
            MonthlyPriceEgp = 1500m,
            AnnualPriceEgp = 15000m,
            MemberLimit = 200,
            TrainerLimit = 10,
            StaffLimit = 5,
        });
        _plans.GetByIdAsync(plan.Id, Arg.Any<CancellationToken>()).Returns(plan);
        _plans.GetByCodeAsync(code, Arg.Any<CancellationToken>()).Returns(plan);
        return plan;
    }

    private GymSubscription GymIsOn(SubscriptionPlan plan)
    {
        var subscription = GymSubscription.Create(new GymSubscriptionDetails { GymId = Gym, PlanId = plan.Id });
        _subscriptions.GetByGymIdAsync(Gym, Arg.Any<CancellationToken>()).Returns(subscription);
        return subscription;
    }

    private async Task<string> MoveToAsync(Guid planId)
    {
        var result = await new ChangeGymPlanCommandHandler(
                _subscriptions, _plans, _changeLog, _unitOfWork, Substitute.For<ICacheService>())
            .Handle(new ChangeGymPlanCommand(Gym, planId, "Upgrade", Guid.NewGuid()), CancellationToken.None);
        return result.IsSuccess ? "moved" : result.Error.Code;
    }

    [Fact]
    public async Task Moving_a_gym_to_another_plan_is_saved_with_a_trace_of_the_old_one()
    {
        var (starter, pro) = (Plan("starter"), Plan("pro"));
        var subscription = GymIsOn(starter);

        await MoveToAsync(pro.Id);

        subscription.PlanId.Should().Be(pro.Id);
        await _changeLog.Received(1).AddAsync(
            Arg.Is<PlanChangeLog>(l => l.GymId == Gym && l.OldValue == starter.Id.ToString() && l.NewValue == pro.Id.ToString()),
            Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_gym_cannot_move_to_a_plan_that_is_switched_off_or_unknown()
    {
        var starter = Plan("starter");
        var retired = Plan("retired");
        retired.Deactivate();
        var subscription = GymIsOn(starter);

        (await MoveToAsync(retired.Id)).Should().NotBe("moved");
        (await MoveToAsync(Guid.NewGuid())).Should().NotBe("moved");

        subscription.PlanId.Should().Be(starter.Id);
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    // Deleting a plan only takes it off the shelf: the gyms on it keep it and everything it opens.
    [Fact]
    public async Task Deleting_a_plan_gyms_are_on_only_switches_it_off_and_those_gyms_keep_it()
    {
        var starter = Plan("starter");
        var subscription = GymIsOn(starter);

        var result = await new DeletePlanCommandHandler(_plans, _unitOfWork)
            .Handle(new DeletePlanCommand(starter.Id), CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        starter.IsActive.Should().BeFalse();
        (subscription.PlanId, subscription.IsActive).Should().Be((starter.Id, true));
        _plans.Received(1).Update(starter);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    private Task ApproveGymAsync() =>
        new GymApprovedIntegrationEventHandler(
                _subscriptions, _plans, _changeLog, _unitOfWork, NullLogger<GymApprovedIntegrationEventHandler>.Instance)
            .Handle(new GymApprovedIntegrationEvent(Gym, Guid.NewGuid()), CancellationToken.None);

    // Without a plan every paid feature is closed, so an approved gym starts on Pro; a gym already
    // on a paid plan keeps it.
    [Theory]
    [InlineData("free", "pro")]
    [InlineData("business", "business")]
    [InlineData("pro", "pro")]
    public async Task An_approved_gym_moves_from_free_to_pro_and_keeps_a_paid_plan(string before, string after)
    {
        Plan("pro");
        var subscription = GymIsOn(before == "pro" ? (await _plans.GetByCodeAsync("pro"))! : Plan(before));

        await ApproveGymAsync();

        subscription.PlanId.Should().Be((await _plans.GetByCodeAsync(after))!.Id);
        await _unitOfWork.Received(before == after ? 0 : 1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // The move to Pro runs seconds after the approval, when the super admin has already chosen a plan.
    // Opening one feature for the gym leaves a line in the same history, and is not a choice of plan.
    [Theory]
    [InlineData("PlanChanged", "free")]
    [InlineData("FeatureOverrideSet", "pro")]
    public async Task Only_a_gym_the_super_admin_put_on_free_stays_on_free_after_its_approval(string change, string after)
    {
        Plan("pro");
        var subscription = GymIsOn(Plan("free"));
        _changeLog.GetByGymIdAsync(Gym, Arg.Any<int>(), Arg.Any<int>(), Arg.Any<CancellationToken>())
            .Returns([PlanChangeLog.Create(new PlanChangeLogDetails { ChangeType = change, ChangedBy = Guid.NewGuid(), GymId = Gym, EntityType = "GymSubscription" })]);

        await ApproveGymAsync();

        subscription.PlanId.Should().Be((await _plans.GetByCodeAsync(after))!.Id);
    }

    [Fact]
    public async Task An_approved_gym_with_no_plan_is_put_on_pro()
    {
        var pro = Plan("pro");

        await ApproveGymAsync();

        await _subscriptions.Received(1).AddAsync(
            Arg.Is<GymSubscription>(s => s.GymId == Gym && s.PlanId == pro.Id && s.IsActive), Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    private static UpdatePlanCommand NoChange(Guid planId) =>
        new(planId, null, null, null, null, null, null, null, null, null, null);

    private Task UpdateAsync(UpdatePlanCommand command) =>
        new UpdatePlanCommandHandler(_plans, _unitOfWork).Handle(command, CancellationToken.None);

    [Fact]
    public async Task Changing_a_plans_price_leaves_its_limits_and_visibility_alone()
    {
        var pro = Plan("pro");

        await UpdateAsync(NoChange(pro.Id) with { MonthlyPrice = 1800m });

        (pro.MonthlyPriceEgp, pro.AnnualPriceEgp).Should().Be((1800m, 15000m));
        (pro.MemberLimit, pro.TrainerLimit, pro.StaffLimit).Should().Be((200, 10, 5));
        (pro.IsActive, pro.IsPublic).Should().Be((true, true));
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Changing_a_plans_limits_or_switching_it_off_is_applied()
    {
        var pro = Plan("pro");

        await UpdateAsync(NoChange(pro.Id) with { MemberLimit = 500, TrainerLimit = 25, StaffLimit = 9, IsActive = false });

        (pro.MemberLimit, pro.TrainerLimit, pro.StaffLimit, pro.IsActive).Should().Be((500, 25, 9, false));
        pro.MonthlyPriceEgp.Should().Be(1500m);
    }

    private async Task<MembershipPlan> MonthlyAfterAsync(Func<UpdateMembershipPlanCommand, UpdateMembershipPlanCommand> edit)
    {
        var monthly = MembershipPlan.Create(new MembershipPlanDetails
        {
            GymId = Gym, Name = "Monthly", DurationDays = 30, Price = Money.Create(900m), Features = new List<string> { "Sauna" },
        });
        var plans = Substitute.For<IMembershipPlanRepository>();
        plans.GetByIdAsync(monthly.Id, Arg.Any<CancellationToken>()).Returns(monthly);

        await new UpdateMembershipPlanCommandHandler(plans, _unitOfWork)
            .Handle(edit(new UpdateMembershipPlanCommand(monthly.Id, null, null, null, null, null)), CancellationToken.None);
        return monthly;
    }

    // The membership the gym sells: a new price must not touch its length, name or perks.
    [Fact]
    public async Task Changing_a_memberships_price_leaves_the_rest_alone()
    {
        var monthly = await MonthlyAfterAsync(c => c with { Price = 1000m });

        monthly.Price.Amount.Should().Be(1000m);
        (monthly.Name, monthly.DurationDays, monthly.IsActive).Should().Be(("Monthly", 30, true));
        monthly.Features.Should().Equal("Sauna");
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Changing_everything_but_the_price_of_a_membership_keeps_the_price()
    {
        var changed = await MonthlyAfterAsync(c => c with
        {
            Name = "Quarter", DurationDays = 90, IsActive = false, Features = new List<string> { "Pool" },
        });

        (changed.Name, changed.DurationDays, changed.IsActive).Should().Be(("Quarter", 90, false));
        changed.Features.Should().Equal("Pool");
        changed.Price.Amount.Should().Be(900m);
    }
}
