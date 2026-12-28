using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// The super admin panel: the list of people and their gyms, the Gym 360 team and its four roles,
/// and the platform settings. Support and analysts look; only the super admin touches the team.
/// </summary>
public sealed class AdminTeamIntegrationTests : BaseIntegrationTest
{
    private const string Users = "api/v1/admin/users";

    public AdminTeamIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    /// <summary>The team's roles as the panel and the token write them.</summary>
    public enum TeamRole { super_admin, admin, support, analyst }

    private HttpClient TeamMember(TeamRole role) =>
        CreateAuthenticatedClient(new TestPrincipal("admin") { AdminRole = role.ToString() });

    /// <summary>The form the panel sends for a new team member.</summary>
    private sealed record NewAdmin(string AdminRole)
    {
        public string Email { get; init; } = $"team-{Guid.NewGuid():N}@test.local";
        public string Password => AccountSeed.Password;
        public string FirstName => "Ayman";
        public string LastName => "Saber";
    }

    private async Task<Guid> CreateAdminAsync(NewAdmin admin) =>
        (await (await CreateAdminClient().PostAsync(Users, admin)).DataAsync(HttpStatusCode.Created)).GetGuid();

    private async Task<JsonElement> ListedAsync(string role, Guid userId, HttpClient? asAdmin = null) =>
        (await (asAdmin ?? CreateAdminClient()).GetDataAsync($"{Users}?role={role}"))
            .EnumerateArray().Single(u => u.GetProperty("id").GetGuid() == userId);

    [Theory]
    [InlineData(TeamRole.super_admin)]
    [InlineData(TeamRole.admin)]
    [InlineData(TeamRole.support)]
    [InlineData(TeamRole.analyst)]
    public async Task A_new_team_member_signs_in_with_the_role_they_were_given(TeamRole adminRole)
    {
        var admin = new NewAdmin(adminRole.ToString());

        var id = await CreateAdminAsync(admin);

        var signIn = await (await HttpClient.PostAsync("api/v1/identity/login", new { admin.Email, admin.Password })).DataAsync();
        var claims = new System.IdentityModel.Tokens.Jwt.JwtSecurityTokenHandler()
            .ReadJwtToken(signIn.GetProperty("accessToken").GetString()).Claims;
        claims.Single(c => c.Type == "adminRole").Value.Should().Be(adminRole.ToString());
        var listed = await ListedAsync("platform_admin", id);
        (listed.GetProperty("adminRole").GetString(), listed.GetProperty("status").GetString()).Should().Be((adminRole.ToString(), "active"));
    }

    [Fact]
    public async Task A_team_member_needs_a_free_email_a_real_password_and_a_known_role()
    {
        var admin = CreateAdminClient();
        var first = new NewAdmin("admin");
        await CreateAdminAsync(first);

        (await admin.PostAsync(Users, first).ErrorCodeAsync()).Should().Be("User.EmailAlreadyExists");
        await admin.PostAsync(Users, new NewAdmin("owner")).ShouldBeAsync(HttpStatusCode.BadRequest);
        await admin.PostAsync(Users, new NewAdmin("admin") { Email = "not an email" }).ShouldBeAsync(HttpStatusCode.BadRequest);
        await admin.PostAsync(Users, new { email = "x@y.com", password = "short", firstName = "", lastName = "", adminRole = "admin" })
            .ShouldBeAsync(HttpStatusCode.BadRequest);
        // The panel may leave the password out: the account is made with one nobody knows.
        await admin.PostAsync(Users, new { email = $"team-{Guid.NewGuid():N}@test.local", firstName = "A", lastName = "B", adminRole = "support" })
            .ShouldBeAsync(HttpStatusCode.Created);
    }

    [Theory]
    [InlineData(TeamRole.admin)]
    [InlineData(TeamRole.support)]
    [InlineData(TeamRole.analyst)]
    public async Task Only_the_super_admin_manages_the_team_and_the_settings(TeamRole adminRole)
    {
        var teamMember = TeamMember(adminRole);
        var superAdminId = await CreateAdminAsync(new("super_admin"));

        await teamMember.PostAsync(Users, new NewAdmin("super_admin")).ShouldBeAsync(HttpStatusCode.Forbidden);
        await teamMember.DeleteAsync($"{Users}/{superAdminId}").ShouldBeAsync(HttpStatusCode.Forbidden);
        await teamMember.PatchAsJsonAsync($"{Users}/{superAdminId}/status", new { status = "suspended" }).ShouldBeAsync(HttpStatusCode.Forbidden);
        await teamMember.PatchAsJsonAsync($"{Users}/{superAdminId}", new { firstName = "X" }).ShouldBeAsync(HttpStatusCode.Forbidden);
        await teamMember.PatchAsJsonAsync("api/v1/admin/platform-config", new { platformName = "X" }).ShouldBeAsync(HttpStatusCode.Forbidden);
        await teamMember.PatchAsJsonAsync("api/v1/admin/security-settings", new { twoFactorRequired = false }).ShouldBeAsync(HttpStatusCode.Forbidden);

        (await ListedAsync("admin", superAdminId, teamMember)).GetProperty("status").GetString().Should().Be("active", "looking is allowed");
    }

    [Theory]
    [InlineData(TeamRole.admin, true)]
    [InlineData(TeamRole.support, false)]
    [InlineData(TeamRole.analyst, false)]
    public async Task An_admin_changes_gyms_and_their_people_and_support_only_looks(TeamRole adminRole, bool mayChange)
    {
        var teamMember = TeamMember(adminRole);
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        var gymId = (await GymSeed.ActiveGymAsync(Factory.Services)).Id;
        var gym = $"api/v1/admin/gyms/{gymId}";

        foreach (var change in new Func<Task<HttpResponseMessage>>[]
                 {
                     () => teamMember.PatchAsJsonAsync($"{Users}/{member.Id}", new { firstName = "Salma" }),
                     () => teamMember.PatchAsJsonAsync($"{Users}/{member.Id}/status", new { status = "suspended" }),
                     () => teamMember.PostAsync($"{gym}/suspend", new { reason = "Not paid" }),
                     () => teamMember.PostAsync($"{gym}/reactivate", new { }),
                     () => teamMember.DeleteAsync(gym)
                 })
            await change().ShouldBeAsync(mayChange ? HttpStatusCode.OK : HttpStatusCode.Forbidden);

        var seen = await TeamMember(adminRole).GetDataAsync($"{Users}/{member.Id}");
        (seen.GetProperty("firstName").GetString(), seen.GetProperty("status").GetString())
            .Should().Be(mayChange ? ("Salma", "suspended") : ("Mona", "active"));
    }

    [Fact]
    public async Task The_list_shows_each_persons_gyms_and_marks_you()
    {
        var gymId = await RegisteredGymAsync(ownerId: Guid.NewGuid());
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee, u => u.LinkToGym(new() { GymId = gymId, Role = UserRole.Trainee, MemberNumber = "1" }));
        var ownerRecord = Guid.NewGuid();
        var owner = await AccountSeed.CreateAsync(Factory.Services, UserRole.GymOwner, u => u.LinkToOwner(ownerRecord));
        var addedFromPanel = await RegisteredGymAsync(ownerId: owner.Id);
        var olderGym = await RegisteredGymAsync(ownerId: ownerRecord);
        var me = await CreateAdminAsync(new("super_admin"));
        var admin = CreateAdminClient(me);

        GymIds(await ListedAsync("trainee", member.Id, admin)).Should().Equal(gymId);
        GymIds(await ListedAsync("owner", owner.Id, admin)).Should().BeEquivalentTo(new[] { addedFromPanel, olderGym },
            "a gym added from the panel is registered under the user, an older one under the owner record");
        GymIds(await admin.GetDataAsync($"{Users}/{owner.Id}")).Should().BeEquivalentTo(new[] { addedFromPanel, olderGym });
        GymIds(await admin.GetDataAsync($"{Users}/{member.Id}")).Should().Equal(gymId);

        var mine = await ListedAsync("admin", me, admin);
        mine.GetProperty("isYou").GetBoolean().Should().BeTrue();
        GymIds(mine).Should().BeEmpty();
        (await ListedAsync("trainee", member.Id, admin)).GetProperty("isYou").GetBoolean().Should().BeFalse();
        var detail = await admin.GetDataAsync($"{Users}/{me}");
        (detail.GetProperty("isYou").GetBoolean(), detail.GetProperty("adminRole").GetString()).Should().Be((true, "super_admin"));
        await admin.GetAsync($"{Users}/{Guid.NewGuid()}").ShouldBeAsync(HttpStatusCode.NotFound);
    }

    [Fact]
    public async Task The_list_can_be_narrowed_to_one_role_newest_first()
    {
        var older = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);
        var newer = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);
        var deleted = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer, u => u.MarkDeleted());
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);

        var coaches = (await CreateAdminClient().GetDataAsync($"{Users}?role=trainer")).EnumerateArray().Select(u => u.GetProperty("id").GetGuid()).ToList();
        var everyone = (await CreateAdminClient().GetDataAsync(Users)).EnumerateArray().Select(u => u.GetProperty("id").GetGuid()).ToList();

        coaches.Should().ContainInOrder(newer.Id, older.Id).And.NotContain(new[] { deleted.Id, member.Id });
        everyone.Should().Contain(new[] { newer.Id, member.Id }).And.NotContain(deleted.Id);
    }

    [Fact]
    public async Task Platform_and_security_settings_are_kept_and_change_one_at_a_time()
    {
        const string config = "api/v1/admin/platform-config";
        const string security = "api/v1/admin/security-settings";
        var admin = CreateAdminClient();
        var untouched = (await admin.GetDataAsync(config)).GetProperty("defaultCurrency").GetString();

        await admin.PatchAsJsonAsync(config, new { platformName = "Gym 360 Egypt", supportEmail = "help@gym360.test" }).ShouldBeAsync(HttpStatusCode.NoContent);
        await admin.PatchAsJsonAsync(config, new { defaultLanguage = "en" }).ShouldBeAsync(HttpStatusCode.NoContent);
        await admin.PatchAsJsonAsync(security, new { twoFactorRequired = false }).ShouldBeAsync(HttpStatusCode.NoContent);
        await admin.PatchAsJsonAsync(security, new { ipWhitelistEnabled = true }).ShouldBeAsync(HttpStatusCode.NoContent);

        var saved = await admin.GetDataAsync(config);
        new[] { "platformName", "defaultLanguage", "defaultCurrency", "supportEmail" }.Select(k => saved.GetProperty(k).GetString())
            .Should().Equal("Gym 360 Egypt", "en", untouched, "help@gym360.test");
        var savedSecurity = await admin.GetDataAsync(security);
        (savedSecurity.GetProperty("twoFactorRequired").GetBoolean(), savedSecurity.GetProperty("ipWhitelistEnabled").GetBoolean())
            .Should().Be((false, true));
    }

    private static IEnumerable<Guid> GymIds(JsonElement user) =>
        user.GetProperty("gyms").EnumerateArray().Select(g => g.TryGetProperty("gymId", out var id) ? id.GetGuid() : g.GetProperty("id").GetGuid());

    private async Task<Guid> RegisteredGymAsync(Guid ownerId) =>
        (await GymSeed.RegisterAsync(Factory.Services, ownerId)).GymId;
}
