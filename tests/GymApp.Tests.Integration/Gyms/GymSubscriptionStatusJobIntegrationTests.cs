using System.Net;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Gyms.Infrastructure.Jobs;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Quartz;
using GymPaymentStatus = GymApp.Modules.Gyms.Domain.Enums.PaymentStatus;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>
/// The background job that moves a gym that does not pay for Gym 360 from "overdue" to "grace
/// period" to "suspended" to "terminated". One day too early closes a paying gym, so each step is
/// tried just before and just after its day. Dates are set in the database; the job runs for real.
/// </summary>
public sealed class GymSubscriptionStatusJobIntegrationTests : BaseIntegrationTest
{
    public GymSubscriptionStatusJobIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    /// <summary>What Billing knows about the gym's subscription; all dates count from today.</summary>
    private sealed record Subscription(
        SubscriptionPaymentStatus Status, int? DueInDays = null, int? OverdueForDays = null, int? GraceEndsInDays = null);

    private async Task<Guid> GymAsync(Action<Gym> state, Subscription? subscription = null)
    {
        var gym = await GymSeed.ActiveGymAsync(Factory.Services, state);
        if (subscription is not null)
            await SubscribeAsync(gym.Id, subscription);
        return gym.Id;
    }

    private async Task SubscribeAsync(Guid gymId, Subscription s)
    {
        using var scope = Factory.Services.CreateScope();
        var billing = scope.ServiceProvider.GetRequiredService<BillingDbContext>();
        billing.GymSubscriptions.Add(GymSubscription.Create(new GymSubscriptionDetails { GymId = gymId, PlanId = Guid.NewGuid() }));
        await billing.SaveChangesAsync();
        await billing.GymSubscriptions.Where(x => x.GymId == gymId).ExecuteUpdateAsync(set => set
            .SetProperty(x => x.PaymentStatus, s.Status)
            .SetProperty(x => x.NextPaymentDue, InDays(s.DueInDays))
            .SetProperty(x => x.OverdueSince, InDays(-s.OverdueForDays))
            .SetProperty(x => x.GracePeriodEndsAt, InDays(s.GraceEndsInDays)));
    }

    // One hour past the day, so "3 days ago" is a little more than three whole days.
    private static DateTime? InDays(int? days) => days is null ? null : DateTime.UtcNow.AddDays(days.Value).AddHours(-1);

    private async Task<Guid> GymSuspendedForAsync(int days)
    {
        var gymId = await GymAsync(g => g.Suspend("Not paid"));
        using var scope = Factory.Services.CreateScope();
        await scope.ServiceProvider.GetRequiredService<GymsDbContext>().Gyms
            .Where(g => g.Id == gymId)
            .ExecuteUpdateAsync(set => set.SetProperty(g => g.SuspendedAt, InDays(-days)));
        return gymId;
    }

    private async Task<(GymStatus Status, GymPaymentStatus Payment, DateTime? GraceEndsAt)> StateAsync(Guid gymId)
    {
        using var scope = Factory.Services.CreateScope();
        var gym = await scope.ServiceProvider.GetRequiredService<GymsDbContext>().Gyms.AsNoTracking().FirstAsync(g => g.Id == gymId);
        return (gym.Status, gym.PaymentStatus, gym.GracePeriodEndsAt);
    }

    /// <summary>Runs the job and waits until it has saved: everything in one run is saved together.</summary>
    private async Task RunJobAsync()
    {
        var witness = await GymSuspendedForAsync(31);
        var scheduler = await Factory.Services.GetRequiredService<ISchedulerFactory>().GetScheduler();
        await scheduler.TriggerJob(new JobKey(nameof(ProcessGymSubscriptionStatusJob)));
        await ApiCalls.EventuallyAsync(async () => (await StateAsync(witness)).Status == GymStatus.Terminated, "the job has run");
    }

    private static void Overdue(Gym gym) => gym.MarkOverdue();

    private static void InGrace(Gym gym)
    {
        gym.MarkOverdue();
        gym.EnterGracePeriod(DateTime.UtcNow.AddDays(14));
    }

    [Fact]
    public async Task Each_step_happens_after_its_day_and_not_before()
    {
        var paid = SubscriptionPaymentStatus.Paid;
        var notYetOverdue = await GymAsync(_ => { }, new(paid, DueInDays: -2));
        var overdue = await GymAsync(_ => { }, new(paid, DueInDays: -3));
        var noDueDate = await GymAsync(_ => { }, new(paid));
        var notYetGrace = await GymAsync(Overdue, new(SubscriptionPaymentStatus.Overdue, OverdueForDays: 6));
        var grace = await GymAsync(Overdue, new(SubscriptionPaymentStatus.Overdue, OverdueForDays: 7));
        var stillInGrace = await GymAsync(InGrace, new(SubscriptionPaymentStatus.GracePeriod, GraceEndsInDays: 1));
        var suspended = await GymAsync(InGrace, new(SubscriptionPaymentStatus.GracePeriod, GraceEndsInDays: 0));
        var stillSuspended = await GymSuspendedForAsync(29);

        await RunJobAsync();

        (await StateAsync(notYetOverdue)).Should().Be((GymStatus.Active, GymPaymentStatus.Paid, null));
        (await StateAsync(overdue)).Should().Be((GymStatus.Active, GymPaymentStatus.Overdue, null));
        (await StateAsync(noDueDate)).Payment.Should().Be(GymPaymentStatus.Paid);
        (await StateAsync(notYetGrace)).Status.Should().Be(GymStatus.Active);
        var inGrace = await StateAsync(grace);
        (inGrace.Status, inGrace.Payment).Should().Be((GymStatus.GracePeriod, GymPaymentStatus.GracePeriod));
        inGrace.GraceEndsAt.Should().BeCloseTo(DateTime.UtcNow.AddDays(14), TimeSpan.FromMinutes(5), "two weeks to pay");
        (await StateAsync(stillInGrace)).Status.Should().Be(GymStatus.GracePeriod);
        (await StateAsync(suspended)).Status.Should().Be(GymStatus.Suspended);
        (await StateAsync(stillSuspended)).Status.Should().Be(GymStatus.Suspended);
    }

    [Fact]
    public async Task A_gym_whose_own_state_has_moved_on_is_left_alone()
    {
        var pending = await PendingGymAsync(new(SubscriptionPaymentStatus.Paid, DueInDays: -30));
        var paidAgain = await GymAsync(_ => { }, new(SubscriptionPaymentStatus.Overdue, OverdueForDays: 30));
        var reactivated = await GymAsync(_ => { }, new(SubscriptionPaymentStatus.GracePeriod, GraceEndsInDays: -30));

        await RunJobAsync();

        (await StateAsync(pending)).Should().Be((GymStatus.PendingApproval, GymPaymentStatus.Paid, null));
        (await StateAsync(paidAgain)).Status.Should().Be(GymStatus.Active);
        (await StateAsync(reactivated)).Status.Should().Be(GymStatus.Active, "the admin let the gym back in");
    }

    private async Task<Guid> PendingGymAsync(Subscription subscription)
    {
        var gym = Gym.Create(Guid.NewGuid(), GymSeed.Details());
        await GymSeed.SaveAsync(Factory.Services, gym);
        await SubscribeAsync(gym.Id, subscription);
        return gym.Id;
    }

    [Fact]
    public async Task A_member_of_a_terminated_gym_is_refused_like_in_a_suspended_one()
    {
        var memberId = Guid.NewGuid();
        var gymId = (await GymSeed.ActiveGymAsync(Factory.Services, g =>
        {
            g.AddMember(new MemberId(memberId));
            g.Suspend("Not paid");
        })).Id;
        var member = CreateTraineeClient(memberId, gymId);
        member.DefaultRequestHeaders.Add("X-Gym-Id", gymId.ToString());
        (await member.GetAsync("api/v1/billing/me/packages").ErrorCodeAsync()).Should().Be("GYM_SUSPENDED");

        using (var scope = Factory.Services.CreateScope())
            await scope.ServiceProvider.GetRequiredService<GymsDbContext>().Gyms.Where(g => g.Id == gymId)
                .ExecuteUpdateAsync(set => set.SetProperty(g => g.Status, GymStatus.Terminated));

        (await member.GetAsync("api/v1/billing/me/packages").ErrorCodeAsync()).Should().Be("GYM_SUSPENDED",
            "after 30 days suspended the gym closes for good, it does not open again");
    }
}
