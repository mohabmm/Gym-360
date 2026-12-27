using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Events;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>The daily reminder to people who finished their free sessions and have not bought a package.</summary>
public sealed class TrialFollowUpJobTests : HardTenancyTest
{
    public TrialFollowUpJobTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private static SessionPackage Trial(GymRegistration gym, DateTime finishedAt)
    {
        var trial = SessionPackage.Create(new SessionPackageDetails
        {
            GymId = gym.GymId,
            TrainerId = Guid.NewGuid(),
            MemberId = Guid.NewGuid(),
            TemplateId = Guid.NewGuid(),
            Name = "Free session",
            TotalSessions = 1,
            PricePerSession = Money.Create(0m),
            TotalPrice = Money.Create(0m),
            AssignedBy = Guid.NewGuid(),
            IsTrial = true,
        });
        trial.UseSession(Guid.NewGuid()).IsSuccess.Should().BeTrue();
        typeof(SessionPackage).GetProperty(nameof(SessionPackage.ExhaustedAt))!.SetValue(trial, finishedAt);
        return trial;
    }

    private static bool WasReminded(SessionPackage trial, PackageMilestone reminder) =>
        (trial.MilestonesSent & (1 << (int)reminder)) != 0;

    private async Task<List<SessionPackage>> RunAndLoadAsync(GymRegistration gym)
    {
        await RunJobAsync("SendTrialFollowUpsJob");
        using var scope = Factory.ScopeFor(gym);
        return await scope.ServiceProvider.GetRequiredService<BillingDbContext>().SessionPackages
            .OrderBy(p => p.ExhaustedAt).ToListAsync();
    }

    private async Task<int> RemindersQueuedAsync(GymRegistration gym) => Convert.ToInt32(await ScalarAsync(
        $"SELECT COUNT(*) FROM {gym.SchemaPrefix}_outbox.outbox_messages WHERE Type = 'SessionPackageMilestoneReachedIntegrationEvent'"));

    [Fact]
    public async Task Each_person_is_reminded_on_their_day_and_only_once()
    {
        var gym = await OpenGymAsync();
        var now = DateTime.UtcNow;
        await Factory.SaveAsync(gym, Trial(gym, now.AddDays(-20)), Trial(gym, now.AddDays(-13)), Trial(gym, now.AddDays(-4)), Trial(gym, now.AddDays(-1)));

        await RunAndLoadAsync(gym);
        (await RemindersQueuedAsync(gym)).Should().Be(2);
        var trials = await RunAndLoadAsync(gym);

        trials.Select(t => WasReminded(t, PackageMilestone.TrialFollowUpDay3)).Should().Equal(false, false, true, false);
        trials.Select(t => WasReminded(t, PackageMilestone.TrialLastChanceDay12)).Should().Equal(false, true, false, false);
        (await RemindersQueuedAsync(gym)).Should().Be(2, "the second run has nobody left to remind");
    }

    [Fact]
    public async Task One_gyms_broken_table_does_not_stop_the_next_gyms_reminders()
    {
        var (broken, healthy) = (await OpenGymAsync(), await OpenGymAsync());
        await Factory.SaveAsync(healthy, Trial(healthy, DateTime.UtcNow.AddDays(-4)));

        await using (await BrokenTable.TakeAsync(ExecuteSqlAsync, $"{broken.SchemaPrefix}_billing", "session_packages"))
            (await RunAndLoadAsync(healthy)).Should().ContainSingle(t => WasReminded(t, PackageMilestone.TrialFollowUpDay3));
    }
}
