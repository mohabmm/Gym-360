using System.IdentityModel.Tokens.Jwt;
using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy.Registry;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Gyms.Infrastructure.Jobs;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Gyms;
using GymApp.Tests.Integration.HardTenancy;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Tenancy;

/// <summary>
/// The life of a gym on the server as it runs in production, where every gym has its own database
/// schemas: the admin adds and approves it, its people sign in, it imports its members, it stops
/// paying, it is deleted.
/// </summary>
public sealed class ProductionTenancyIntegrationTests : HardTenancyTest
{
    public ProductionTenancyIntegrationTests(HardTenancyWebAppFactory factory)
        : base(factory) { }

    private Task<User> AccountAtAsync(GymRegistration gym, UserRole role, string? memberNumber = null) =>
        AccountSeed.CreateAsync(Factory.Services, role, u => u.LinkToGym(new() { GymId = gym.GymId, Role = role, MemberNumber = memberNumber }).IsSuccess.Should().BeTrue());

    private Task<HttpResponseMessage> SignInAsync(User user) =>
        Factory.CreateClient().PostAsync("api/v1/identity/login", new { Email = user.Email.Value, AccountSeed.Password });

    private async Task<HttpClient> SignedInAsync(User user)
    {
        var client = Factory.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", await TokenOfAsync(user));
        return client;
    }

    private async Task<string> TokenOfAsync(User user) =>
        (await (await SignInAsync(user)).DataAsync()).GetProperty("accessToken").GetString()!;

    private async Task InGymAsync(GymRegistration gym, Func<GymsDbContext, Task> work)
    {
        using var scope = Factory.ScopeFor(gym);
        await work(scope.ServiceProvider.GetRequiredService<GymsDbContext>());
    }

    private static IEnumerable<string?> Names(JsonElement gyms) =>
        gyms.EnumerateArray().Select(g => g.GetProperty("name").GetString());

    [Fact]
    public async Task A_new_gym_is_in_the_admins_list_page_by_page_and_by_name()
    {
        var family = Guid.NewGuid().ToString("N");
        foreach (var branch in new[] { "Maadi", "Dokki", "جيم زايد" })
            await OpenGymAsync($"{family} {branch}");

        var first = await AdminClient().GetDataAsync($"api/v1/gyms?page=1&pageSize=2&name={family.ToUpperInvariant()}");
        var second = await AdminClient().GetDataAsync($"api/v1/gyms?page=2&pageSize=2&name={family}");

        (first.GetProperty("totalCount").GetInt32(), first.GetProperty("totalPages").GetInt32()).Should().Be((3, 2));
        Names(first.GetProperty("items")).Should().Equal($"{family} Dokki", $"{family} Maadi");
        Names(second.GetProperty("items")).Should().Equal($"{family} جيم زايد");
        (await AdminClient().GetDataAsync($"api/v1/gyms?name={Guid.NewGuid():N}")).GetProperty("totalPages").GetInt32().Should().Be(0);
        (await AdminClient().GetDataAsync("api/v1/gyms?page=0&pageSize=0")).GetProperty("pageSize").GetInt32().Should().Be(20);
    }

    [Fact]
    public async Task A_gym_waits_in_the_pending_list_until_the_admin_answers()
    {
        var approve = await OpenGymAsync(new NewGym("Approve me") { AutoApprove = false });
        var reject = await OpenGymAsync(new NewGym("Reject me") { AutoApprove = false });
        var running = await OpenGymAsync("Running");

        (await PendingIdsAsync()).Should().Contain(new[] { approve.GymId, reject.GymId }).And.NotContain(running.GymId);

        await AdminClient().PostAsync($"api/v1/admin/gyms/{approve.GymId}/approve", new { }).ShouldBeAsync(HttpStatusCode.OK);
        await AdminClient().PostAsync($"api/v1/admin/gyms/{reject.GymId}/reject", new { reason = "Not a gym" }).ShouldBeAsync(HttpStatusCode.OK);

        (await PendingIdsAsync()).Should().NotContain(new[] { approve.GymId, reject.GymId });
        (await StatusAsync(approve)).Should().Be("Active");
        (await StatusAsync(reject)).Should().Be("Rejected");
    }

    private async Task<List<Guid>> PendingIdsAsync() =>
        (await AdminClient().GetDataAsync("api/v1/gyms/pending")).EnumerateArray().Select(g => g.GetProperty("id").GetGuid()).ToList();

    private async Task<string?> StatusAsync(GymRegistration gym) =>
        (await AdminClient().GetDataAsync($"api/v1/gyms/{gym.GymId}")).GetProperty("status").GetString();

    [Fact]
    public async Task A_managers_token_says_manager_and_opens_only_their_own_gym()
    {
        var gym = await OpenGymAsync("Token Gym");
        var otherGym = await OpenGymAsync("Other Gym");
        var manager = await AccountAtAsync(gym, UserRole.GymStaff);
        await InGymAsync(gym, async db =>
        {
            db.StaffRoles.Add(StaffRole.Create(gym.GymId, manager.Id, StaffRoleType.Manager));
            await db.SaveChangesAsync();
        });

        var token = await TokenOfAsync(manager);

        var claims = new JwtSecurityTokenHandler().ReadJwtToken(token).Claims.ToLookup(c => c.Type, c => c.Value);
        claims["gymId"].Should().Equal(gym.GymId.ToString());
        claims["staffSubRole"].Should().Equal("Manager");
        var client = await SignedInAsync(manager);
        await client.GetAsync($"api/v1/gyms/{gym.GymId}/members?page=1&pageSize=10").ShouldBeAsync(HttpStatusCode.OK);
        await client.GetAsync($"api/v1/gyms/{otherGym.GymId}/members?page=1&pageSize=10").ShouldBeAsync(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task A_coach_the_gym_removed_can_not_sign_in_and_the_others_can()
    {
        var gym = await OpenGymAsync("Coaches Gym");
        var removed = await AccountAtAsync(gym, UserRole.Trainer);
        var working = await AccountAtAsync(gym, UserRole.Trainer);
        var unregisteredGym = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer,
            u => u.LinkToGym(new() { GymId = Guid.NewGuid(), Role = UserRole.Trainer }));

        await AdminClient().PostAsync($"api/v1/gyms/{gym.GymId}/trainers/{removed.Id}/reject", new { }).ShouldBeAsync(HttpStatusCode.OK);

        await SignInAsync(removed).ShouldBeAsync(HttpStatusCode.Forbidden);
        await SignInAsync(working).ShouldBeAsync(HttpStatusCode.OK);
        await SignInAsync(unregisteredGym).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task An_uploaded_member_sheet_is_really_imported()
    {
        var gym = await OpenGymAsync("Import Gym");
        var desk = await SignedInAsync(await AccountAtAsync(gym, UserRole.GymStaff));
        var sheet = new ImportSheet().Member(new("7824", "Sara", AccountSeed.NewPhone())).Payment(new("7824", 700));

        var jobId = (await (await desk.PostAsync($"api/v1/gyms/{gym.GymId}/imports", sheet.AsUpload())).DataAsync(HttpStatusCode.Created)).GetGuid();

        await BackgroundJob.RunQueuedAsync(Factory.Services, "data-imports");
        await RunJobAsync("ProcessOutboxMessagesJob");

        (await desk.GetDataAsync($"api/v1/gyms/{gym.GymId}/imports/{jobId}")).GetProperty("status").GetString().Should().Be("Completed");
        (await desk.GetDataAsync($"api/v1/gyms/{gym.GymId}/members?page=1&pageSize=10")).GetProperty("totalCount").GetInt32()
            .Should().Be(1, "the member is on the gym's list");
    }

    [Fact]
    public async Task One_gym_with_a_broken_database_does_not_stop_the_payment_job_for_the_gyms_after_it()
    {
        var brokenGym = await RegisterUnreachableGymAsync();
        var gym = await OpenGymAsync("Not paying");
        await AdminClient().PostAsync($"api/v1/admin/gyms/{gym.GymId}/suspend", new { reason = "Not paid" }).ShouldBeAsync(HttpStatusCode.OK);
        await InGymAsync(gym, db => db.Gyms.ExecuteUpdateAsync(set => set.SetProperty(g => g.SuspendedAt, DateTime.UtcNow.AddDays(-31))));

        await RunJobAsync(nameof(ProcessGymSubscriptionStatusJob));

        (await StatusAsync(gym)).Should().Be("Terminated", "its turn came");
        await InRegistryAsync(registry => registry.Gyms.Where(g => g.GymId == brokenGym.GymId).ExecuteDeleteAsync());
    }

    private async Task InRegistryAsync(Func<TenantRegistryDbContext, Task> work)
    {
        using var scope = Factory.Services.CreateScope();
        await work(scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>());
    }

    /// <summary>A gym in the registry whose tables are missing, like one whose set-up broke half-way.</summary>
    private async Task<GymRegistration> RegisterUnreachableGymAsync()
    {
        var gym = new GymRegistration
        {
            GymId = Guid.NewGuid(),
            OwnerId = Guid.NewGuid(),
            Name = "Half made",
            Slug = Guid.NewGuid().ToString("N"),
            SchemaPrefix = $"g{Random.Shared.Next(100_000_000, 999_999_999)}",
            Status = "Active",
            CreatedAt = DateTime.UtcNow
        };
        await InRegistryAsync(registry =>
        {
            registry.Gyms.Add(gym);
            return registry.SaveChangesAsync();
        });
        return gym;
    }

    [Fact]
    public async Task Deleting_a_gym_frees_its_people_and_leaves_other_gyms_alone()
    {
        var gym = await OpenGymAsync("Closing Gym");
        var otherGym = await OpenGymAsync("Staying Gym");
        var member = await AccountAtAsync(gym, UserRole.Trainee, "0001");
        var otherMember = await AccountAtAsync(otherGym, UserRole.Trainee, "0001");

        await AdminClient().DeleteAsync($"api/v1/admin/gyms/{gym.GymId}").ShouldBeAsync(HttpStatusCode.OK);

        await AdminClient().GetAsync($"api/v1/gyms/{gym.GymId}").ShouldBeAsync(HttpStatusCode.NotFound);
        (await StatusAsync(otherGym)).Should().Be("Active");
        (await AccountSeed.FindAsync(Factory.Services, member.Id))!.GymMemberships.Should().BeEmpty("they can join another gym now");
        (await AccountSeed.FindAsync(Factory.Services, otherMember.Id))!.GymMemberships.Should().ContainSingle(m => m.IsActiveAt(otherGym.GymId));
    }

    [Fact]
    public async Task An_owner_reads_the_totals_of_all_their_gyms_and_of_nobody_elses()
    {
        var ownerId = Guid.NewGuid();
        var gym = await OpenGymAsync("Maadi", ownerId);
        await OpenGymAsync("Dokki", ownerId);
        await InGymAsync(gym, async db =>
        {
            var maadi = await db.Gyms.SingleAsync(g => g.Id == gym.GymId);
            maadi.AddTrainer(new TrainerId(Guid.NewGuid()));
            maadi.AddMember(new MemberId(Guid.NewGuid()));
            await db.SaveChangesAsync();
        });
        var owner = OwnerClient(Guid.NewGuid(), ownerId);

        var body = await (await owner.GetAsync($"api/v1/owners/{ownerId}/dashboard")).Content.ReadAsStringAsync();

        var totals = JsonDocument.Parse(body).RootElement;
        totals.GetProperty("totalGyms").GetInt32().Should().Be(2);
        totals.GetProperty("totalActiveMembers").GetInt32().Should().Be(1);
        totals.GetProperty("totalTrainers").GetInt32().Should().Be(1);
        await owner.GetAsync($"api/v1/owners/{Guid.NewGuid()}/dashboard").ShouldBeAsync(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task A_members_copy_of_their_data_holds_every_part_of_the_product()
    {
        var gym = await OpenGymAsync("My data");
        var member = await AccountAtAsync(gym, UserRole.Trainee, "0001");
        await InGymAsync(gym, async db =>
        {
            var form = new OnboardingDetails { MedicalHistory = "Asthma" };
            db.AddRange(
                CheckIn.Create(gym.GymId, member.Id, CheckInMethod.QR, null),
                MemberOnboarding.Create(gym.GymId, member.Id, form),
                CheckIn.Create(gym.GymId, Guid.NewGuid(), CheckInMethod.QR, null));
            await db.SaveChangesAsync();
        });

        var data = (await (await SignedInAsync(member)).GetDataAsync("api/v1/identity/my-data")).GetProperty("data");

        data.EnumerateObject().Should().HaveCountGreaterThan(5);
        data.GetRawText().Should().NotContain("temporarily unavailable");
        data.GetProperty("Gyms").GetProperty("checkIns").GetArrayLength().Should().Be(1, "only their own visits");
        data.GetProperty("Gyms").GetRawText().Should().Contain("Asthma");
        data.GetProperty("Identity").GetRawText().Should().Contain(gym.GymId.ToString());
    }
}
