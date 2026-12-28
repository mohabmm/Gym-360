using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// Settings, Security on the super admin site: whether new people start with a password of their
/// own, and whether the "choose a new password" screen can be skipped. The apps learn both from the
/// answers they already read (sign-in, session renewed, "who am I", their profile).
/// </summary>
public sealed class FirstPasswordSwitchesIntegrationTests : BaseIntegrationTest
{
    private const string Settings = "api/v1/admin/security-settings";
    private const string Chosen = "Chosen-now-2";

    private readonly Guid _gymId = Guid.NewGuid();

    public FirstPasswordSwitchesIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    /// <summary>Other tests share this database: leave it as it was found.</summary>
    public override async Task DisposeAsync()
    {
        await SwitchAsync(new { ownFirstPassword = false, canSkipNewPassword = true });
        await base.DisposeAsync();
    }

    private Task SwitchAsync(object change) =>
        CreateAdminClient().PatchAsJsonAsync(Settings, change).ShouldBeAsync(HttpStatusCode.NoContent);

    private async Task<(string Email, string Password)> AddCoachAsync()
    {
        var email = NewEmail();
        var created = await (await CreateStaffClient(gymId: _gymId).PostAsync(
            "api/v1/identity/users/staff-create-trainer",
            new { firstName = "Omar", lastName = "Coach", phone = AccountSeed.NewPhone(), email })).DataAsync(HttpStatusCode.Created);
        return (email, created.GetProperty("initialPassword").GetString()!);
    }

    private async Task<JsonElement> SignInAsync(string email, string password) =>
        await (await HttpClient.PostAsync("api/v1/identity/login", new { email, password })).DataAsync();

    private async Task<JsonElement> OpenAgainAsync(JsonElement session) =>
        await (await HttpClient.PostAsync(
            "api/v1/identity/refresh-token", new { refreshToken = session.GetProperty("refreshToken").GetString() })).DataAsync();

    private static (bool Asked, bool CanSkip) NewPassword(JsonElement session) => InUser(session.GetProperty("user"));

    private static (bool Asked, bool CanSkip) InUser(JsonElement user) =>
        (user.GetProperty("onFirstPassword").GetBoolean(), user.GetProperty("canSkipNewPassword").GetBoolean());

    private HttpClient SignedIn(JsonElement session)
    {
        var client = Factory.CreateClient();
        client.DefaultRequestHeaders.Authorization = new("Bearer", session.GetProperty("accessToken").GetString());
        return client;
    }

    [Fact]
    public async Task A_new_coach_starts_with_the_shared_password_is_asked_for_another_and_then_no_more()
    {
        var (email, first) = await AddCoachAsync();
        first.Should().Be(StaffCreatedAccount.DefaultPassword);

        var session = await SignInAsync(email, first);
        NewPassword(session).Should().Be((true, true));
        session = await OpenAgainAsync(session);
        NewPassword(session).Should().Be((true, true));
        InUser(await SignedIn(session).GetDataAsync("api/v1/identity/me")).Should().Be((true, true));
        InUser(await SignedIn(session).GetDataAsync("api/v1/identity/profile")).Should().Be((true, true));

        await SignedIn(session).PostAsync("api/v1/identity/change-password", new
        {
            currentPassword = first,
            newPassword = Chosen,
            refreshToken = session.GetProperty("refreshToken").GetString()
        }).ShouldBeAsync(HttpStatusCode.OK);

        NewPassword(await OpenAgainAsync(session)).Should().Be((false, false));
        NewPassword(await SignInAsync(email, Chosen)).Should().Be((false, false));
    }

    [Fact]
    public async Task At_production_each_person_starts_with_their_own_and_the_screen_cannot_be_skipped_from_that_moment()
    {
        var (oldEmail, shared) = await AddCoachAsync();
        var openPhone = await SignInAsync(oldEmail, shared);

        await SwitchAsync(new { ownFirstPassword = true, canSkipNewPassword = false });

        NewPassword(await OpenAgainAsync(openPhone)).Should().Be((true, false), "a phone that skipped it before is asked again");
        var (email, own) = await AddCoachAsync();
        own.Should().NotBe(StaffCreatedAccount.DefaultPassword);
        NewPassword(await SignInAsync(email, own)).Should().Be((true, false));
    }

    [Fact]
    public async Task Each_switch_changes_by_itself_and_the_page_shows_what_is_saved()
    {
        (await SavedAsync()).Should().Be((false, true));

        await SwitchAsync(new { ownFirstPassword = true });
        (await SavedAsync()).Should().Be((true, true));

        await SwitchAsync(new { canSkipNewPassword = false });
        (await SavedAsync()).Should().Be((true, false));
    }

    private async Task<(bool OwnForEach, bool CanSkip)> SavedAsync()
    {
        var saved = await CreateAdminClient().GetDataAsync(Settings);
        return (saved.GetProperty("ownFirstPassword").GetBoolean(), saved.GetProperty("canSkipNewPassword").GetBoolean());
    }

    [Fact]
    public async Task Nobody_from_a_gym_can_see_or_change_the_switches()
    {
        var owner = CreateGymOwnerClient(gymId: _gymId);

        await owner.GetAsync(Settings).ShouldBeAsync(HttpStatusCode.Forbidden);
        await owner.PatchAsJsonAsync(Settings, new { canSkipNewPassword = false }).ShouldBeAsync(HttpStatusCode.Forbidden);
        (await SavedAsync()).Should().Be((false, true));
    }

    [Fact]
    public async Task A_receptionist_starts_with_the_password_the_owner_is_told_and_is_asked_for_their_own()
    {
        var gym = (await GymSeed.ActiveGymAsync(Factory.Services)).Id;
        var email = NewEmail();

        var created = await (await CreateGymOwnerClient(gymId: gym).PostAsync(
            $"api/v1/gyms/{gym}/staff/create", new { email, firstName = "Sara", lastName = "Desk" })).DataAsync(HttpStatusCode.Created);

        NewPassword(await SignInAsync(email, created.GetProperty("initialPassword").GetString()!)).Should().Be((true, true));
    }

    // The super admin types these, so somebody else knows them too.
    [Fact]
    public async Task An_owner_and_a_platform_admin_are_asked_for_their_own_too()
    {
        var (owner, colleague) = (NewEmail(), NewEmail());

        await CreateAdminClient().PostAsync("api/v1/admin/owners", new
        {
            email = owner, password = AccountSeed.Password, firstName = "Hany", lastName = "Adel", companyName = "Maadi Gym", billingEmail = owner
        }).ShouldBeAsync(HttpStatusCode.Created);
        await CreateAdminClient().PostAsync("api/v1/admin/users", new
        {
            email = colleague, password = AccountSeed.Password, firstName = "Ayman", lastName = "Saber", adminRole = "support"
        }).ShouldBeAsync(HttpStatusCode.Created);

        NewPassword(await SignInAsync(owner, AccountSeed.Password)).Should().Be((true, true));
        NewPassword(await SignInAsync(colleague, AccountSeed.Password)).Should().Be((true, true));
    }

    private static string NewEmail() => $"new-{Guid.NewGuid():N}@test.local";
}
