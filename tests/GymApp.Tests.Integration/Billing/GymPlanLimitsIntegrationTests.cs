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

    private enum Plan { Free, Starter, Pro, Business }

    private static string CodeOf(Plan plan) => plan.ToString().ToLowerInvariant();

    private Task<SubscriptionPlan> PlanAsync(Plan plan)
    {
        var code = CodeOf(plan);
        return GetService<BillingDbContext>().SubscriptionPlans.AsNoTracking().SingleAsync(p => p.Code == code);
    }

    /// <summary>A gym as our server sees it; it reads as its id in an address.</summary>
    private sealed record TestedGym(Guid Id, GymPlanLimitsIntegrationTests Test)
    {
        public async Task<(int Members, int Coaches, int Staff)> LimitsAsync()
        {
            var plans = Test.GetService<IGymPlanService>();
            return (await plans.GetMemberLimitAsync(Id), await plans.GetTrainerLimitAsync(Id), await plans.GetStaffLimitAsync(Id));
        }

        public async Task<bool> IsInTestingModeAsync() =>
            (await PtTestGym.DataAsync(Test.CreateTrainerClient(gymId: Id), $"api/v1/gyms/{Id}/settings/testing-mode"))
            .GetProperty("enabled").GetBoolean();

        public override string ToString() => Id.ToString();
    }

    private async Task<TestedGym> GymOnAsync(Plan plan, string preset = FeatureRegistry.BusinessPreset)
    {
        var gym = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), preset);
        var billing = GetService<BillingDbContext>();
        billing.GymSubscriptions.Add(GymSubscription.Create(
            new GymSubscriptionDetails { GymId = gym, PlanId = (await PlanAsync(plan)).Id }));
        await billing.SaveChangesAsync();
        return new TestedGym(gym, this);
    }

    private static (int, int, int) SeatsOf(SubscriptionPlan plan) => (plan.MemberLimit, plan.TrainerLimit, plan.StaffLimit);

    [Fact]
    public async Task A_gym_gets_the_seats_of_its_own_plan_and_a_new_plans_seats_at_once()
    {
        var gym = await GymOnAsync(Plan.Starter);
        var (starter, pro) = (await PlanAsync(Plan.Starter), await PlanAsync(Plan.Pro));

        (await gym.LimitsAsync()).Should().Be(SeatsOf(starter));
        (await GetService<IGymPlanService>().GetPlanCodeAsync(gym.Id)).Should().Be("starter");

        (await CreateAdminClient().PutAsJsonAsync(
            $"api/v1/admin/gyms/{gym}/subscription/plan", new { planId = pro.Id, reason = "upgrade" })).EnsureSuccessStatusCode();
        (await gym.LimitsAsync()).Should().Be(SeatsOf(pro));
        (await PtTestGym.DataAsync(CreateAdminClient(), $"api/v1/admin/gyms/{gym}/subscription")).GetProperty("planCode").GetString().Should().Be("pro");
    }

    [Fact]
    public async Task A_private_training_gym_gets_the_business_seats_whatever_plan_it_is_on()
    {
        var gym = await GymOnAsync(Plan.Free, FeatureRegistry.PtModulePreset);

        (await gym.LimitsAsync()).Should().Be(SeatsOf(await PlanAsync(Plan.Business)));
    }

    [Fact]
    public async Task A_gym_with_no_plan_gets_the_smallest_seats_not_an_error()
    {
        var gym = new TestedGym(await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), FeatureRegistry.BusinessPreset), this);

        (await gym.LimitsAsync()).Should().Be((25, 1, 1));
        (await GetService<IGymPlanService>().GetPlanCodeAsync(gym.Id)).Should().Be("free");
        (await GetService<IGymPlanService>().GetPhotoLimitPerMemberAsync(gym.Id)).Should().Be(5);
        (await gym.IsInTestingModeAsync()).Should().BeFalse();
    }

    [Fact]
    public async Task Testing_mode_is_switched_by_the_owner_for_their_gym_only_and_works_at_once()
    {
        var (gym, other) = (await GymOnAsync(Plan.Pro), await GymOnAsync(Plan.Pro));
        var owner = CreateGymOwnerClient(gymId: gym.Id);
        (await gym.IsInTestingModeAsync()).Should().BeFalse();

        (await owner.PostAsJsonAsync($"api/v1/gyms/{gym}/settings/testing-mode", new { enabled = true })).EnsureSuccessStatusCode();
        (await gym.IsInTestingModeAsync()).Should().BeTrue();
        (await other.IsInTestingModeAsync()).Should().BeFalse();

        (await owner.PostAsJsonAsync($"api/v1/gyms/{gym}/settings/testing-mode", new { enabled = false })).EnsureSuccessStatusCode();
        (await gym.IsInTestingModeAsync()).Should().BeFalse();
    }

    [Fact]
    public async Task An_extra_the_admin_gives_one_gym_is_listed_by_name_and_can_be_taken_back()
    {
        var gym = await GymOnAsync(Plan.Pro);
        var overrides = $"api/v1/admin/gyms/{gym}/feature-overrides";

        (await CreateAdminClient().PostAsJsonAsync(overrides, new { featureCode = TestingMode, enabled = true, reason = "demo" })).EnsureSuccessStatusCode();
        var extra = (await PtTestGym.DataAsync(CreateAdminClient(), $"api/v1/admin/gyms/{gym}/feature-overrides")).EnumerateArray().Single();
        extra.GetProperty("featureCode").GetString().Should().Be(TestingMode);
        extra.GetProperty("featureName").GetString().Should().NotBeNullOrEmpty().And.NotBe("Unknown");
        extra.GetProperty("reason").GetString().Should().Be("demo");
        (await gym.IsInTestingModeAsync()).Should().BeTrue();

        (await CreateAdminClient().DeleteAsync($"{overrides}/{extra.GetProperty("featureId").GetGuid()}")).EnsureSuccessStatusCode();
        (await PtTestGym.DataAsync(CreateAdminClient(), $"api/v1/admin/gyms/{gym}/feature-overrides")).GetArrayLength().Should().Be(0);
        (await gym.IsInTestingModeAsync()).Should().BeFalse();
    }

    [Fact]
    public async Task The_admin_adds_a_feature_renames_it_and_puts_it_on_a_plan()
    {
        var admin = CreateAdminClient();
        var code = $"f_{Guid.NewGuid():N}"[..20];
        var starter = await PlanAsync(Plan.Starter);
        (await admin.PostAsJsonAsync("api/v1/admin/features", new { code, name = "Towels", category = "Desk" })).EnsureSuccessStatusCode();
        (await admin.PostAsJsonAsync("api/v1/admin/features", new { code, name = "Again" })).IsSuccessStatusCode.Should().BeFalse("the code is taken");
        async Task<JsonElement> FeatureAsync() => (await PtTestGym.DataAsync(CreateAdminClient(), "api/v1/admin/features")).EnumerateArray().Single(f => f.GetProperty("code").GetString() == code);
        var id = (await FeatureAsync()).GetProperty("id").GetGuid();

        (await admin.PutAsJsonAsync($"api/v1/admin/features/{id}", new { name = "Clean towels" })).EnsureSuccessStatusCode();
        var renamed = await FeatureAsync();
        renamed.GetProperty("name").GetString().Should().Be("Clean towels");
        renamed.GetProperty("category").GetString().Should().Be("Desk", "what was not sent stays");
        renamed.GetProperty("isActive").GetBoolean().Should().BeTrue();

        async Task<(bool On, int? Limit)> OnStarterAsync()
        {
            var cell = (await PtTestGym.DataAsync(CreateAdminClient(), "api/v1/admin/plans/feature-matrix")).GetProperty("matrix").EnumerateArray()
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
        var starter = await PlanAsync(Plan.Starter);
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
        var gym = await GymOnAsync(Plan.Pro);

        (await PtTestGym.DataAsync(CreateStaffClient(gymId: gym.Id), "api/v1/billing/my-subscription"))
            .GetProperty("planCode").GetString().Should().Be("pro");
        (await CreateStaffClient().GetAsync("api/v1/billing/my-subscription")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    /// <summary>Somebody whose account is being made, with their own email and phone.</summary>
    private sealed record Newcomer
    {
        public string FirstName { get; } = "Mona";
        public string LastName { get; } = "Adel";
        public string Email { get; } = $"new-{Guid.NewGuid():N}@test.local";
        public string Phone { get; } = AccountSeed.NewPhone();
        public string Password { get; init; } = AccountSeed.Password;
        public string? StaffSubRole { get; init; }
    }

    private Task<HttpResponseMessage> SignInAsync(Newcomer person) =>
        HttpClient.PostAsJsonAsync("api/v1/identity/login", new { person.Email, person.Password });

    public enum Boss { TheOwner, OurAdmin }

    // The account was made before the plan was looked at: refused at the desk, it could still sign in and open the gym.
    [Theory]
    [InlineData(Boss.TheOwner)]
    [InlineData(Boss.OurAdmin)]
    public async Task Someone_there_is_no_seat_for_gets_no_account(Boss boss)
    {
        var gym = await GymOnAsync(Plan.Free);
        var (first, second) = (new Newcomer(), new Newcomer());
        var (asker, staff) = boss == Boss.OurAdmin
            ? (CreateAdminClient(), $"api/v1/admin/gyms/{gym}/staff/create")
            : (CreateGymOwnerClient(gymId: gym.Id), $"api/v1/gyms/{gym}/staff/create");

        (await asker.PostAsJsonAsync(staff, first)).StatusCode.Should().Be(HttpStatusCode.Created);
        (await asker.PostAsJsonAsync(staff, second)).IsSuccessStatusCode.Should().BeFalse("the plan has one seat");

        (await SignInAsync(first)).StatusCode.Should().Be(HttpStatusCode.OK);
        (await SignInAsync(second)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task A_new_colleague_needs_a_password_of_eight_letters()
    {
        var gym = await GymOnAsync(Plan.Pro);

        (await CreateGymOwnerClient(gymId: gym.Id).PostAsJsonAsync($"api/v1/gyms/{gym}/staff/create", new Newcomer { Password = "short12" }))
            .StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task A_job_that_does_not_exist_makes_no_account_either() =>
        await NoAccountIsMadeAsync(await GymOnAsync(Plan.Pro), new Newcomer { StaffSubRole = "Cleaner" });

    [Fact]
    public async Task A_gym_that_does_not_exist_makes_no_account_either() =>
        await NoAccountIsMadeAsync(new TestedGym(Guid.NewGuid(), this), new Newcomer { StaffSubRole = "Manager" });

    private async Task NoAccountIsMadeAsync(TestedGym gym, Newcomer person)
    {
        (await CreateAdminClient().PostAsJsonAsync($"api/v1/admin/gyms/{gym}/staff/create", person)).IsSuccessStatusCode.Should().BeFalse();

        (await SignInAsync(person)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task A_member_the_plan_has_no_room_for_can_be_added_after_the_gym_upgrades()
    {
        var gym = await GymOnAsync(Plan.Free);
        var full = await GetService<GymsDbContext>().Gyms.SingleAsync(g => g.Id == gym.Id);
        for (var count = full.MemberIds.Count; count < 25; count++)
            full.AddMember(new MemberId(Guid.NewGuid()));
        await GetService<GymsDbContext>().SaveChangesAsync();
        var (desk, member) = (CreateStaffClient(gymId: gym.Id), new Newcomer());

        (await desk.PostAsJsonAsync("api/v1/identity/users/staff-create", member)).IsSuccessStatusCode.Should().BeFalse();
        (await CreateAdminClient().PutAsJsonAsync(
            $"api/v1/admin/gyms/{gym}/subscription/plan", new { planId = (await PlanAsync(Plan.Pro)).Id, reason = "upgrade" })).EnsureSuccessStatusCode();

        (await desk.PostAsJsonAsync("api/v1/identity/users/staff-create", member)).StatusCode.Should().Be(HttpStatusCode.Created);
    }
}
