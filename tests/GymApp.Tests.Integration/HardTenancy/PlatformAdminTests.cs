using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>What the platform admin sees and changes must cover every gym, not only the first one that joined.</summary>
public sealed class PlatformAdminTests : HardTenancyTest
{
    public PlatformAdminTests(HardTenancyWebAppFactory factory) : base(factory) { }

    /// <summary>A new gym that is already on its plan (the gym's outbox has run).</summary>
    private async Task<GymRegistration> OpenSubscribedGymAsync()
    {
        var gym = await OpenGymAsync();
        await RunJobAsync("ProcessOutboxMessagesJob");
        return gym;
    }

    private async Task<JsonElement> PlanAsync(string code) =>
        (await GetDataAsync(AdminClient(), "api/v1/admin/plans")).EnumerateArray()
            .Single(p => p.GetProperty("code").GetString() == code);

    private async Task<decimal> MonthlyPriceInAsync(GymRegistration gym, string code)
    {
        using var scope = Factory.ScopeFor(gym);
        return await scope.ServiceProvider.GetRequiredService<BillingDbContext>().SubscriptionPlans
            .Where(p => p.Code == code).Select(p => p.MonthlyPriceEgp).SingleAsync();
    }

    private async Task<int> MemberLimitAsync(GymRegistration gym)
    {
        using var scope = Factory.ScopeFor(gym);
        return await scope.ServiceProvider.GetRequiredService<IGymPlanService>().GetMemberLimitAsync(gym.GymId);
    }

    private async Task AddPeopleAsync(GymRegistration gym, int members, int coaches)
    {
        using var scope = Factory.ScopeFor(gym);
        var gyms = scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        var row = await gyms.Gyms.SingleAsync(g => g.Id == gym.GymId);
        for (var i = 0; i < members; i++) row.AddMember(new MemberId(Guid.NewGuid()));
        for (var i = 0; i < coaches; i++) row.AddTrainer(new TrainerId(Guid.NewGuid()));
        await gyms.SaveChangesAsync();
    }

    private static int GymsIn(JsonElement analytics, string city) =>
        analytics.GetProperty("cityRevenue").EnumerateArray()
            .Where(c => c.GetProperty("city").GetString() == city).Sum(c => c.GetProperty("gymCount").GetInt32());

    private static decimal PaidIn(JsonElement analytics, string city) =>
        analytics.GetProperty("cityRevenue").EnumerateArray()
            .Where(c => c.GetProperty("city").GetString() == city).Sum(c => c.GetProperty("revenue").GetDecimal());

    private static int Kpi(JsonElement analytics, string name) => analytics.GetProperty("kpis").GetProperty(name).GetInt32();

    [Fact]
    public async Task The_platform_numbers_add_up_every_gym()
    {
        var before = await GetDataAsync(AdminClient(), "api/v1/admin/analytics");
        var (first, second) = (await OpenSubscribedGymAsync(), await OpenSubscribedGymAsync());
        await AddPeopleAsync(first, members: 2, coaches: 1);
        await AddPeopleAsync(second, members: 3, coaches: 1);

        var after = await GetDataAsync(AdminClient(), "api/v1/admin/analytics");

        (Kpi(after, "totalGyms") - Kpi(before, "totalGyms")).Should().Be(2);
        (Kpi(after, "totalMembers") - Kpi(before, "totalMembers")).Should().Be(5);
        (Kpi(after, "totalTrainers") - Kpi(before, "totalTrainers")).Should().Be(2);
        var proPrice = (await PlanAsync("pro")).GetProperty("monthlyPriceEgp").GetDecimal();
        (after.GetProperty("kpis").GetProperty("mrr").GetDecimal() - before.GetProperty("kpis").GetProperty("mrr").GetDecimal())
            .Should().Be(2 * proPrice, "both new gyms are on Pro");
        after.GetProperty("gymGrowth").EnumerateArray().Last().GetProperty("value").GetDecimal()
            .Should().Be(Kpi(after, "totalGyms"), "every gym here joined this month");
        (GymsIn(after, "New Cairo") - GymsIn(before, "New Cairo")).Should().Be(2);
        (PaidIn(after, "New Cairo") - PaidIn(before, "New Cairo")).Should().Be(2 * proPrice, "a city shows what its gyms pay");
        var plans = after.GetProperty("planDistribution").EnumerateArray().ToList();
        plans.Sum(p => p.GetProperty("percentage").GetDecimal()).Should().BeApproximately(100m, 0.05m);
        plans.Select(p => p.GetProperty("plan").GetString()).Should().OnlyHaveUniqueItems();
    }

    // The gym lists of the super admin site show these: before, every gym was "No plan" at EGP 0.
    [Fact]
    public async Task Each_gym_is_listed_with_its_own_plan_and_price_until_its_subscription_ends()
    {
        async Task<List<JsonElement>> PlansOfAsync(Guid gymId) => (await GetDataAsync(AdminClient(), "api/v1/admin/gyms/plans"))
            .EnumerateArray().Where(p => p.GetProperty("gymId").GetGuid() == gymId).ToList();
        var gym = await OpenSubscribedGymAsync();
        var pro = await PlanAsync("pro");

        var listed = (await PlansOfAsync(gym.GymId)).Should().ContainSingle().Subject;
        listed.GetProperty("planName").GetString().Should().Be(pro.GetProperty("name").GetString());
        listed.GetProperty("monthlyPriceEgp").GetDecimal().Should().Be(pro.GetProperty("monthlyPriceEgp").GetDecimal()).And.BePositive();

        await SqlAsync($"UPDATE {gym.SchemaPrefix}_billing.gym_subscriptions SET IsActive = 0");
        var afterItEnded = await PlansOfAsync(gym.GymId);
        await SqlAsync($"UPDATE {gym.SchemaPrefix}_billing.gym_subscriptions SET IsActive = 1");
        afterItEnded.Should().BeEmpty();
    }

    [Fact]
    public async Task Gyms_that_stopped_paying_show_in_the_churn_rate()
    {
        async Task<decimal> ChurnAsync() => (await GetDataAsync(AdminClient(), "api/v1/admin/analytics/churn"))
            .GetProperty("metrics").GetProperty("churnRate").GetDecimal();
        var (_, left) = (await OpenSubscribedGymAsync(), await OpenSubscribedGymAsync());
        (await ChurnAsync()).Should().Be(0m);
        var gyms = await SubscribedGymsAsync();

        await SqlAsync($"UPDATE {left.SchemaPrefix}_billing.gym_subscriptions SET IsActive = 0");
        var churn = await ChurnAsync();
        await SqlAsync($"UPDATE {left.SchemaPrefix}_billing.gym_subscriptions SET IsActive = 1");

        churn.Should().Be(Math.Round(100m / gyms, 2));
    }

    // Other tests leave gyms behind that were refused before they ever had a plan.
    private async Task<int> SubscribedGymsAsync()
    {
        using var scope = Factory.Services.CreateScope();
        var subscribed = 0;
        foreach (var gym in await scope.ServiceProvider.GetRequiredService<IGymRegistry>().GetActiveAsync(default))
        {
            using var own = Factory.ScopeFor(gym);
            subscribed += await own.ServiceProvider.GetRequiredService<BillingDbContext>().GymSubscriptions.CountAsync();
        }

        return subscribed;
    }

    // Plan changes used to be saved in the first gym's own copy only: no other gym ever got them,
    // and the next restart copied the old plan back over that one too.
    [Fact]
    public async Task A_plan_change_reaches_every_gym_and_survives_a_restart()
    {
        var (first, second) = (await OpenSubscribedGymAsync(), await OpenSubscribedGymAsync());
        var starter = await PlanAsync("starter");
        var url = $"api/v1/admin/plans/{starter.GetProperty("id").GetGuid()}";
        var oldPrice = starter.GetProperty("monthlyPriceEgp").GetDecimal();

        (await AdminClient().PutAsJsonAsync(url, new { monthlyPrice = oldPrice + 111 })).EnsureSuccessStatusCode();

        foreach (var gym in new[] { first, second })
            (await MonthlyPriceInAsync(gym, "starter")).Should().Be(oldPrice + 111);
        await using (var restarted = Factory.WithWebHostBuilder(_ => { }))
            await HardTenancyWebAppFactory.PauseSchedulerAsync(restarted.Services);
        (await MonthlyPriceInAsync(second, "starter")).Should().Be(oldPrice + 111);
        (await PlanAsync("starter")).GetProperty("monthlyPriceEgp").GetDecimal().Should().Be(oldPrice + 111);
        (await AdminClient().PutAsJsonAsync(url, new { monthlyPrice = oldPrice })).EnsureSuccessStatusCode();
    }

    [Fact]
    public async Task A_new_plan_can_be_given_to_any_gym_at_once_and_its_member_limit_applies_right_away()
    {
        var gym = await OpenSubscribedGymAsync();
        var limitOnPro = await MemberLimitAsync(gym);
        var created = await DataAsync(await AdminClient().PostAsJsonAsync("api/v1/admin/plans", new
        {
            code = $"plan-{Guid.NewGuid():N}"[..20], name = "Special", monthlyPrice = 10, annualPrice = 100,
            memberLimit = 7, trainerLimit = 2, staffLimit = 2, isPublic = false, sortOrder = 99,
        }));

        (await AdminClient().PutAsJsonAsync(
            $"api/v1/admin/gyms/{gym.GymId}/subscription/plan", new { planId = created.GetGuid(), reason = "deal" })).EnsureSuccessStatusCode();

        limitOnPro.Should().NotBe(7);
        (await MemberLimitAsync(gym)).Should().Be(7);
        var newest = (await GetDataAsync(AdminClient(), "api/v1/admin/plan-change-log?page=1&pageSize=5")).GetProperty("items")[0];
        newest.GetProperty("gymId").GetGuid().Should().Be(gym.GymId);
        newest.GetProperty("newValue").GetGuid().Should().Be(created.GetGuid());
        await AdminClient().DeleteAsync($"api/v1/admin/plans/{created.GetGuid()}");
    }
}
