using System.IdentityModel.Tokens.Jwt;
using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;
using GymApp.Common.Infrastructure.Authentication;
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
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Quartz;

namespace GymApp.Tests.Integration.Tenancy;

/// <summary>
/// The life of a gym on the server as it runs in production, where every gym has its own database
/// schemas: the admin adds and approves it, its people sign in, it imports its members, it stops
/// paying, it is deleted. See <see cref="HardTenancyHost"/>.
/// </summary>
public sealed class ProductionTenancyIntegrationTests : BaseIntegrationTest
{
    private WebApplicationFactory<Program> _server = default!;
    private HttpClient _admin = default!;

    public ProductionTenancyIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    public override async Task InitializeAsync()
    {
        _server = await HardTenancyHost.GetAsync(Factory);
        _admin = ClientFor(new AccessTokenClaims(Guid.NewGuid(), "admin@test.local", "admin")
        {
            AdminRole = "super_admin",
            PrincipalType = "PlatformAdmin"
        });
    }

    private HttpClient ClientFor(AccessTokenClaims claims) =>
        WithToken(_server.Services.GetRequiredService<IJwtTokenService>().GenerateAccessToken(claims));

    private HttpClient WithToken(string token)
    {
        var client = _server.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return client;
    }

    private async Task<Guid> RegisterGymAsync(string name, Guid? ownerId = null, bool approved = true)
    {
        var response = await _admin.PostAsync("api/v1/gyms", new
        {
            OwnerId = ownerId ?? Guid.NewGuid(),
            Name = name,
            Address = new { Street = "1 Test St", City = "Cairo", State = "Cairo", Country = "Egypt", ZipCode = "11511" },
            Contact = new { Phone = "+201234567890", Email = "gym@test.com" },
            AutoApprove = approved
        });
        return (await response.DataAsync(HttpStatusCode.Created)).GetGuid();
    }

    private Task<User> AccountAtAsync(Guid gymId, UserRole role, string? memberNumber = null) =>
        AccountSeed.CreateAsync(_server.Services, role, u => u.LinkToGym(gymId, role, null, memberNumber).IsSuccess.Should().BeTrue());

    private Task<HttpResponseMessage> SignInAsync(User user) =>
        _server.CreateClient().PostAsync("api/v1/identity/login", new { Email = user.Email.Value, AccountSeed.Password });

    private async Task<HttpClient> SignedInAsync(User user) =>
        WithToken((await (await SignInAsync(user)).DataAsync()).GetProperty("accessToken").GetString()!);

    private async Task InGymAsync(Guid gymId, Func<GymsDbContext, Task> work)
    {
        using var scope = await _server.ScopeForGymAsync(gymId);
        await work(scope.ServiceProvider.GetRequiredService<GymsDbContext>());
    }

    private Task AddStaffRoleAsync(Guid gymId, Guid userId, StaffRoleType role) => InGymAsync(gymId, async db =>
    {
        db.StaffRoles.Add(StaffRole.Create(gymId, userId, role));
        await db.SaveChangesAsync();
    });

    private static IEnumerable<string?> Names(JsonElement gyms) =>
        gyms.EnumerateArray().Select(g => g.GetProperty("name").GetString());

    private static string UniqueName(string name) => $"{name} {Guid.NewGuid():N}";

    [Fact]
    public async Task A_new_gym_is_in_the_admins_list_page_by_page_and_by_name()
    {
        var family = Guid.NewGuid().ToString("N");
        foreach (var branch in new[] { "Maadi", "Dokki", "جيم زايد" })
            await RegisterGymAsync($"{family} {branch}");

        var first = await _admin.GetDataAsync($"api/v1/gyms?page=1&pageSize=2&name={family.ToUpperInvariant()}");
        var second = await _admin.GetDataAsync($"api/v1/gyms?page=2&pageSize=2&name={family}");

        (first.GetProperty("totalCount").GetInt32(), first.GetProperty("totalPages").GetInt32()).Should().Be((3, 2));
        Names(first.GetProperty("items")).Should().Equal($"{family} Dokki", $"{family} Maadi");
        Names(second.GetProperty("items")).Should().Equal($"{family} جيم زايد");
        (await _admin.GetDataAsync($"api/v1/gyms?name={Guid.NewGuid():N}")).GetProperty("totalPages").GetInt32().Should().Be(0);
        (await _admin.GetDataAsync("api/v1/gyms?page=0&pageSize=0")).GetProperty("pageSize").GetInt32().Should().Be(20);
    }

    [Fact]
    public async Task A_gym_waits_in_the_pending_list_until_the_admin_answers()
    {
        var approve = await RegisterGymAsync(UniqueName("Approve me"), approved: false);
        var reject = await RegisterGymAsync(UniqueName("Reject me"), approved: false);
        var running = await RegisterGymAsync(UniqueName("Running"));

        (await PendingIdsAsync()).Should().Contain(new[] { approve, reject }).And.NotContain(running);

        await _admin.PostAsync($"api/v1/admin/gyms/{approve}/approve", new { }).ShouldBeAsync(HttpStatusCode.OK);
        await _admin.PostAsync($"api/v1/admin/gyms/{reject}/reject", new { reason = "Not a gym" }).ShouldBeAsync(HttpStatusCode.OK);

        (await PendingIdsAsync()).Should().NotContain(new[] { approve, reject });
        (await StatusAsync(approve)).Should().Be("Active");
        (await StatusAsync(reject)).Should().Be("Rejected");
    }

    private async Task<List<Guid>> PendingIdsAsync() =>
        (await _admin.GetDataAsync("api/v1/gyms/pending")).EnumerateArray().Select(g => g.GetProperty("id").GetGuid()).ToList();

    private async Task<string?> StatusAsync(Guid gymId) =>
        (await _admin.GetDataAsync($"api/v1/gyms/{gymId}")).GetProperty("status").GetString();

    [Fact]
    public async Task A_managers_token_says_manager_and_opens_only_their_own_gym()
    {
        var gymId = await RegisterGymAsync(UniqueName("Token Gym"));
        var otherGymId = await RegisterGymAsync(UniqueName("Other Gym"));
        var manager = await AccountAtAsync(gymId, UserRole.GymStaff);
        await AddStaffRoleAsync(gymId, manager.Id, StaffRoleType.Manager);

        var token = (await (await SignInAsync(manager)).DataAsync()).GetProperty("accessToken").GetString()!;

        var claims = new JwtSecurityTokenHandler().ReadJwtToken(token).Claims.ToLookup(c => c.Type, c => c.Value);
        claims["gymId"].Should().Equal(gymId.ToString());
        claims["staffSubRole"].Should().Equal("Manager");
        var client = WithToken(token);
        await client.GetAsync($"api/v1/gyms/{gymId}/members?page=1&pageSize=10").ShouldBeAsync(HttpStatusCode.OK);
        await client.GetAsync($"api/v1/gyms/{otherGymId}/members?page=1&pageSize=10").ShouldBeAsync(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task A_coach_the_gym_removed_can_not_sign_in_and_the_others_can()
    {
        var gymId = await RegisterGymAsync(UniqueName("Coaches Gym"));
        var removed = await AccountAtAsync(gymId, UserRole.Trainer);
        var working = await AccountAtAsync(gymId, UserRole.Trainer);
        var unregisteredGym = await AccountAtAsync(Guid.NewGuid(), UserRole.Trainer);

        await _admin.PostAsync($"api/v1/gyms/{gymId}/trainers/{removed.Id}/reject", new { }).ShouldBeAsync(HttpStatusCode.OK);

        await SignInAsync(removed).ShouldBeAsync(HttpStatusCode.Forbidden);
        await SignInAsync(working).ShouldBeAsync(HttpStatusCode.OK);
        await SignInAsync(unregisteredGym).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task An_uploaded_member_sheet_is_really_imported()
    {
        var gymId = await RegisterGymAsync(UniqueName("Import Gym"));
        await EnableEverythingAsync(gymId);
        var desk = await SignedInAsync(await AccountAtAsync(gymId, UserRole.GymStaff));
        var sheet = new ImportSheet().Member("7824", "Sara", AccountSeed.NewPhone()).Payment("7824", 700);

        var jobId = (await (await desk.PostAsync($"api/v1/gyms/{gymId}/imports", sheet.AsUpload())).DataAsync(HttpStatusCode.Created)).GetGuid();

        await ApiCalls.EventuallyAsync(async () =>
                (await desk.GetDataAsync($"api/v1/gyms/{gymId}/imports/{jobId}")).GetProperty("status").GetString() == "Completed",
            "the upload does not stay Pending", timeoutSeconds: 30);
        await ApiCalls.EventuallyAsync(async () =>
                (await desk.GetDataAsync($"api/v1/gyms/{gymId}/members?page=1&pageSize=10")).GetProperty("totalCount").GetInt32() == 1,
            "the member is on the gym's list");
    }

    private async Task EnableEverythingAsync(Guid gymId)
    {
        using var scope = _server.Services.CreateScope();
        var flags = scope.ServiceProvider.GetRequiredService<GymApp.Common.Application.FeatureFlags.IFeatureFlagAdminService>();
        (await flags.SetGymPresetAsync(new[] { gymId }, "business",
            new GymApp.Common.Application.FeatureFlags.AdminActor(Guid.NewGuid(), "test"))).IsSuccess.Should().BeTrue();
    }

    [Fact]
    public async Task One_gym_with_a_broken_database_does_not_stop_the_payment_job_for_the_gyms_after_it()
    {
        var brokenGymId = await RegisterUnreachableGymAsync();
        var gymId = await RegisterGymAsync(UniqueName("Not paying"));
        await _admin.PostAsync($"api/v1/admin/gyms/{gymId}/suspend", new { reason = "Not paid" }).ShouldBeAsync(HttpStatusCode.OK);
        await InGymAsync(gymId, db => db.Gyms.ExecuteUpdateAsync(set => set.SetProperty(g => g.SuspendedAt, DateTime.UtcNow.AddDays(-31))));

        var scheduler = await _server.Services.GetRequiredService<ISchedulerFactory>().GetScheduler();
        await scheduler.TriggerJob(new JobKey(nameof(ProcessGymSubscriptionStatusJob)));

        await ApiCalls.EventuallyAsync(async () => await StatusAsync(gymId) == "Terminated", "its turn came", timeoutSeconds: 30);
        await InRegistryAsync(registry => registry.Gyms.Where(g => g.GymId == brokenGymId).ExecuteDeleteAsync());
    }

    private async Task InRegistryAsync(Func<TenantRegistryDbContext, Task> work)
    {
        using var scope = _server.Services.CreateScope();
        await work(scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>());
    }

    /// <summary>A gym in the registry whose tables are missing, like one whose set-up broke half-way.</summary>
    private async Task<Guid> RegisterUnreachableGymAsync()
    {
        var gym = new GymRegistration
        {
            GymId = Guid.NewGuid(),
            OwnerId = Guid.NewGuid(),
            Name = UniqueName("Half made"),
            Slug = Guid.NewGuid().ToString("N"),
            SchemaPrefix = $"g{Random.Shared.Next(100000, 999999)}",
            Status = "Active",
            CreatedAt = DateTime.UtcNow
        };
        await InRegistryAsync(registry =>
        {
            registry.Gyms.Add(gym);
            return registry.SaveChangesAsync();
        });
        return gym.GymId;
    }

    [Fact]
    public async Task Deleting_a_gym_frees_its_people_and_leaves_other_gyms_alone()
    {
        var gymId = await RegisterGymAsync(UniqueName("Closing Gym"));
        var otherGymId = await RegisterGymAsync(UniqueName("Staying Gym"));
        var member = await AccountAtAsync(gymId, UserRole.Trainee, "0001");
        var otherMember = await AccountAtAsync(otherGymId, UserRole.Trainee, "0001");

        await _admin.DeleteAsync($"api/v1/admin/gyms/{gymId}").ShouldBeAsync(HttpStatusCode.OK);

        await _admin.GetAsync($"api/v1/gyms/{gymId}").ShouldBeAsync(HttpStatusCode.NotFound);
        (await StatusAsync(otherGymId)).Should().Be("Active");
        (await AccountSeed.FindAsync(_server.Services, member.Id))!.GymMemberships.Should().BeEmpty("they can join another gym now");
        (await AccountSeed.FindAsync(_server.Services, otherMember.Id))!.GymMemberships.Should().ContainSingle(m => m.IsActiveAt(otherGymId));
    }

    [Fact]
    public async Task An_owner_reads_the_totals_of_all_their_gyms_and_of_nobody_elses()
    {
        var ownerId = Guid.NewGuid();
        var gymId = await RegisterGymAsync(UniqueName("Maadi"), ownerId);
        await RegisterGymAsync(UniqueName("Dokki"), ownerId);
        await AccountAtAsync(gymId, UserRole.Trainer);
        await InGymAsync(gymId, async db =>
        {
            db.GymMembers.Add(GymMember.Create(gymId, Guid.NewGuid(), "0001", null));
            await db.SaveChangesAsync();
        });
        var owner = ClientFor(new AccessTokenClaims(Guid.NewGuid(), "owner@test.local", "gym_owner") { OwnerId = ownerId });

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
        var gymId = await RegisterGymAsync(UniqueName("My data"));
        var member = await AccountAtAsync(gymId, UserRole.Trainee, "0001");
        await InGymAsync(gymId, async db =>
        {
            var form = new OnboardingDetails { MedicalHistory = "Asthma" };
            db.AddRange(
                CheckIn.Create(gymId, member.Id, CheckInMethod.QR, null),
                MemberOnboarding.Create(gymId, member.Id, form),
                CheckIn.Create(gymId, Guid.NewGuid(), CheckInMethod.QR, null));
            await db.SaveChangesAsync();
        });

        var data = (await (await SignedInAsync(member)).GetDataAsync("api/v1/identity/my-data")).GetProperty("data");

        data.EnumerateObject().Should().HaveCountGreaterThan(5);
        data.GetRawText().Should().NotContain("temporarily unavailable");
        data.GetProperty("Gyms").GetProperty("checkIns").GetArrayLength().Should().Be(1, "only their own visits");
        data.GetProperty("Gyms").GetRawText().Should().Contain("Asthma");
        data.GetProperty("Identity").GetRawText().Should().Contain(gymId.ToString());
    }
}
