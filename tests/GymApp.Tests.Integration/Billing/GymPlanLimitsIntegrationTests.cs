using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Tests.Integration.Billing;

/// <summary>What a gym's plan with us allows it (members, coaches, staff), and the extras an admin switches for one gym.</summary>
public sealed class GymPlanLimitsIntegrationTests : BaseIntegrationTest
{
    private const string TestingMode = "early_session_start";

    public GymPlanLimitsIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private Task<SubscriptionPlan> PlanAsync(string code) =>
        GetService<BillingDbContext>().SubscriptionPlans.AsNoTracking().SingleAsync(p => p.Code == code);

    private async Task<Guid> GymOnAsync(string planCode, string preset = FeatureRegistry.BusinessPreset)
    {
        var gym = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), preset);
        var billing = GetService<BillingDbContext>();
        billing.GymSubscriptions.Add(GymSubscription.Create(
            new GymSubscriptionDetails { GymId = gym, PlanId = (await PlanAsync(planCode)).Id }));
        await billing.SaveChangesAsync();
        return gym;
    }

    private async Task<(int Members, int Coaches, int Staff)> LimitsAsync(Guid gym)
    {
        var plans = GetService<IGymPlanService>();
        return (await plans.GetMemberLimitAsync(gym), await plans.GetTrainerLimitAsync(gym), await plans.GetStaffLimitAsync(gym));
    }

    private static (int, int, int) SeatsOf(SubscriptionPlan plan) => (plan.MemberLimit, plan.TrainerLimit, plan.StaffLimit);

    private Task<JsonElement> AdminReadsAsync(string url) => PtTestGym.DataAsync(CreateAdminClient(), $"api/v1/admin/{url}");

    private async Task<bool> TestingModeAsync(Guid gym) =>
        (await PtTestGym.DataAsync(CreateTrainerClient(gymId: gym), $"api/v1/gyms/{gym}/settings/testing-mode"))
        .GetProperty("enabled").GetBoolean();

    [Fact]
    public async Task A_gym_gets_the_seats_of_its_own_plan_and_a_new_plans_seats_at_once()
    {
        var gym = await GymOnAsync("starter");
        var (starter, pro) = (await PlanAsync("starter"), await PlanAsync("pro"));

        (await LimitsAsync(gym)).Should().Be(SeatsOf(starter));
        (await GetService<IGymPlanService>().GetPlanCodeAsync(gym)).Should().Be("starter");

        (await CreateAdminClient().PutAsJsonAsync(
            $"api/v1/admin/gyms/{gym}/subscription/plan", new { planId = pro.Id, reason = "upgrade" })).EnsureSuccessStatusCode();
        (await LimitsAsync(gym)).Should().Be(SeatsOf(pro));
        (await AdminReadsAsync($"gyms/{gym}/subscription")).GetProperty("planCode").GetString().Should().Be("pro");
    }

    [Fact]
    public async Task A_private_training_gym_gets_the_business_seats_whatever_plan_it_is_on()
    {
        var gym = await GymOnAsync("free", FeatureRegistry.PtModulePreset);

        (await LimitsAsync(gym)).Should().Be(SeatsOf(await PlanAsync("business")));
    }

    [Fact]
    public async Task A_gym_with_no_plan_gets_the_smallest_seats_not_an_error()
    {
        var gym = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), FeatureRegistry.BusinessPreset);

        (await LimitsAsync(gym)).Should().Be((25, 1, 1));
        (await GetService<IGymPlanService>().GetPlanCodeAsync(gym)).Should().Be("free");
        (await GetService<IGymPlanService>().GetPhotoLimitPerMemberAsync(gym)).Should().Be(5);
        (await TestingModeAsync(gym)).Should().BeFalse();
    }

    [Fact]
    public async Task Testing_mode_is_switched_by_the_owner_for_their_gym_only_and_works_at_once()
    {
        var (gym, other) = (await GymOnAsync("pro"), await GymOnAsync("pro"));
        var owner = CreateGymOwnerClient(gymId: gym);
        (await TestingModeAsync(gym)).Should().BeFalse();

        (await owner.PostAsJsonAsync($"api/v1/gyms/{gym}/settings/testing-mode", new { enabled = true })).EnsureSuccessStatusCode();
        (await TestingModeAsync(gym)).Should().BeTrue();
        (await TestingModeAsync(other)).Should().BeFalse();

        (await owner.PostAsJsonAsync($"api/v1/gyms/{gym}/settings/testing-mode", new { enabled = false })).EnsureSuccessStatusCode();
        (await TestingModeAsync(gym)).Should().BeFalse();
    }

    [Fact]
    public async Task An_extra_the_admin_gives_one_gym_is_listed_by_name_and_can_be_taken_back()
    {
        var gym = await GymOnAsync("pro");
        var overrides = $"api/v1/admin/gyms/{gym}/feature-overrides";

        (await CreateAdminClient().PostAsJsonAsync(overrides, new { featureCode = TestingMode, enabled = true, reason = "demo" })).EnsureSuccessStatusCode();
        var extra = (await AdminReadsAsync($"gyms/{gym}/feature-overrides")).EnumerateArray().Single();
        extra.GetProperty("featureCode").GetString().Should().Be(TestingMode);
        extra.GetProperty("featureName").GetString().Should().NotBeNullOrEmpty().And.NotBe("Unknown");
        extra.GetProperty("reason").GetString().Should().Be("demo");
        (await TestingModeAsync(gym)).Should().BeTrue();

        (await CreateAdminClient().DeleteAsync($"{overrides}/{extra.GetProperty("featureId").GetGuid()}")).EnsureSuccessStatusCode();
        (await AdminReadsAsync($"gyms/{gym}/feature-overrides")).GetArrayLength().Should().Be(0);
        (await TestingModeAsync(gym)).Should().BeFalse();
    }

    [Fact]
    public async Task The_admin_adds_a_feature_renames_it_and_puts_it_on_a_plan()
    {
        var admin = CreateAdminClient();
        var code = $"f_{Guid.NewGuid():N}"[..20];
        var starter = await PlanAsync("starter");
        (await admin.PostAsJsonAsync("api/v1/admin/features", new { code, name = "Towels", category = "Desk" })).EnsureSuccessStatusCode();
        (await admin.PostAsJsonAsync("api/v1/admin/features", new { code, name = "Again" })).IsSuccessStatusCode.Should().BeFalse("the code is taken");
        async Task<JsonElement> FeatureAsync() => (await AdminReadsAsync("features")).EnumerateArray().Single(f => f.GetProperty("code").GetString() == code);
        var id = (await FeatureAsync()).GetProperty("id").GetGuid();

        (await admin.PutAsJsonAsync($"api/v1/admin/features/{id}", new { name = "Clean towels" })).EnsureSuccessStatusCode();
        var renamed = await FeatureAsync();
        renamed.GetProperty("name").GetString().Should().Be("Clean towels");
        renamed.GetProperty("category").GetString().Should().Be("Desk", "what was not sent stays");
        renamed.GetProperty("isActive").GetBoolean().Should().BeTrue();

        async Task<(bool On, int? Limit)> OnStarterAsync()
        {
            var cell = (await AdminReadsAsync("plans/feature-matrix")).GetProperty("matrix").EnumerateArray()
                .Single(m => m.GetProperty("planId").GetGuid() == starter.Id && m.GetProperty("featureId").GetGuid() == id);
            var limit = cell.GetProperty("limitValue");
            return (cell.GetProperty("isEnabled").GetBoolean(), limit.ValueKind == JsonValueKind.Null ? null : limit.GetInt32());
        }
        var cellUrl = $"api/v1/admin/plans/{starter.Id}/features/{id}";
        (await admin.PutAsJsonAsync(cellUrl, new { isEnabled = true, limitValue = 3 })).EnsureSuccessStatusCode();
        (await OnStarterAsync()).Should().Be((true, 3));
        (await admin.PutAsJsonAsync(cellUrl, new { isEnabled = false, limitValue = (int?)null })).EnsureSuccessStatusCode();
        (await OnStarterAsync()).Should().Be((false, null));
        (await admin.PutAsJsonAsync($"api/v1/admin/plans/{starter.Id}/features", new { features = new[] { new { featureId = id, isEnabled = true, limitValue = 9 } } })).EnsureSuccessStatusCode();
        (await OnStarterAsync()).Should().Be((true, 9));

        (await admin.PutAsJsonAsync($"api/v1/admin/features/{id}", new { isActive = false })).EnsureSuccessStatusCode();
        (await FeatureAsync()).GetProperty("isActive").GetBoolean().Should().BeFalse();
    }

    [Fact]
    public async Task A_plan_or_feature_that_does_not_exist_is_said_to_be_missing()
    {
        var (admin, nothing) = (CreateAdminClient(), Guid.NewGuid());
        var starter = await PlanAsync("starter");
        var toggle = new { isEnabled = true };

        (await admin.PutAsJsonAsync($"api/v1/admin/features/{nothing}", new { name = "x" })).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await admin.PutAsJsonAsync($"api/v1/admin/plans/{nothing}/features/{nothing}", toggle)).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await admin.PutAsJsonAsync($"api/v1/admin/plans/{starter.Id}/features/{nothing}", toggle)).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await admin.PutAsJsonAsync($"api/v1/admin/plans/{starter.Id}", new { monthlyPrice = -1 })).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await admin.PutAsJsonAsync($"api/v1/admin/plans/{starter.Id}", new { memberLimit = -1 })).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task Everyone_in_a_gym_can_read_the_gyms_own_plan_but_not_without_a_gym()
    {
        var gym = await GymOnAsync("pro");

        (await PtTestGym.DataAsync(CreateStaffClient(gymId: gym), "api/v1/billing/my-subscription"))
            .GetProperty("planCode").GetString().Should().Be("pro");
        (await CreateStaffClient().GetAsync("api/v1/billing/my-subscription")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    private static object Newcomer(string email, string? role = null, string password = AccountSeed.Password) => new
    {
        firstName = "Mona", lastName = "Adel", email, password, phone = AccountSeed.NewPhone(), staffSubRole = role,
    };

    private Task<HttpResponseMessage> SignInAsync(string email) =>
        HttpClient.PostAsJsonAsync("api/v1/identity/login", new { email, password = AccountSeed.Password });

    // The account was made before the plan was looked at: refused at the desk, it could still sign in and open the gym.
    [Theory]
    [InlineData("api/v1/gyms/{0}/staff/create")]
    [InlineData("api/v1/admin/gyms/{0}/staff/create")]
    public async Task Someone_there_is_no_seat_for_gets_no_account(string url)
    {
        var gym = await GymOnAsync("free");
        var (first, second) = ($"desk-{Guid.NewGuid():N}@test.local", $"desk-{Guid.NewGuid():N}@test.local");
        var asker = url.Contains("/admin/") ? CreateAdminClient() : CreateGymOwnerClient(gymId: gym);
        var staff = string.Format(url, gym);

        (await asker.PostAsJsonAsync(staff, Newcomer(first))).StatusCode.Should().Be(HttpStatusCode.Created);
        (await asker.PostAsJsonAsync(staff, Newcomer(second))).IsSuccessStatusCode.Should().BeFalse("the plan has one seat");

        (await SignInAsync(first)).StatusCode.Should().Be(HttpStatusCode.OK);
        (await SignInAsync(second)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task A_new_colleague_needs_a_password_of_eight_letters()
    {
        var gym = await GymOnAsync("pro");

        (await CreateGymOwnerClient(gymId: gym).PostAsJsonAsync($"api/v1/gyms/{gym}/staff/create", Newcomer("short@test.local", password: "short12")))
            .StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Theory]
    [InlineData(true, "Cleaner")]
    [InlineData(false, "Manager")]
    public async Task A_job_or_a_gym_that_does_not_exist_makes_no_account_either(bool realGym, string role)
    {
        var gym = realGym ? await GymOnAsync("pro") : Guid.NewGuid();
        var email = $"desk-{Guid.NewGuid():N}@test.local";

        (await CreateAdminClient().PostAsJsonAsync($"api/v1/admin/gyms/{gym}/staff/create", Newcomer(email, role))).IsSuccessStatusCode.Should().BeFalse();

        (await SignInAsync(email)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task A_member_the_plan_has_no_room_for_can_be_added_after_the_gym_upgrades()
    {
        var gym = await GymOnAsync("free");
        var full = await GetService<GymsDbContext>().Gyms.SingleAsync(g => g.Id == gym);
        for (var count = full.MemberIds.Count; count < 25; count++)
            full.AddMember(new MemberId(Guid.NewGuid()));
        await GetService<GymsDbContext>().SaveChangesAsync();
        var (desk, member) = (CreateStaffClient(gymId: gym), Newcomer($"member-{Guid.NewGuid():N}@test.local"));

        (await desk.PostAsJsonAsync("api/v1/identity/users/staff-create", member)).IsSuccessStatusCode.Should().BeFalse();
        (await CreateAdminClient().PutAsJsonAsync(
            $"api/v1/admin/gyms/{gym}/subscription/plan", new { planId = (await PlanAsync("pro")).Id, reason = "upgrade" })).EnsureSuccessStatusCode();

        (await desk.PostAsJsonAsync("api/v1/identity/users/staff-create", member)).StatusCode.Should().Be(HttpStatusCode.Created);
    }
}
