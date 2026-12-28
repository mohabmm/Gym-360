using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Authentication;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>
/// A gym the super admin suspended keeps all its data to look at and can change none of it; support
/// accounts look at every gym in the same way. Both used to work on as if nothing had happened.
/// </summary>
public sealed class SuspendedGymTests : HardTenancyTest
{
    public SuspendedGymTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private Task<HttpResponseMessage> AsAdminAsync(GymRegistration gym, string what) =>
        AdminClient().PostAsJsonAsync($"api/v1/admin/gyms/{gym.GymId}/{what}", new { reason = "Not paid" });

    private async Task<HttpResponseMessage> TakePaymentAsync(HttpClient desk, GymRegistration gym) =>
        await desk.PostAsJsonAsync("api/v1/billing/payments", new
        {
            gymId = gym.GymId, memberId = (await AddMembersAsync(gym, 1))[0], amount = 500, paymentMethod = "Cash", purpose = "Membership",
        });

    private static object NewPerson() => new
    {
        firstName = "Sara", lastName = "Member", phone = AccountSeed.NewPhone(), email = $"s-{Guid.NewGuid():N}@test.com",
    };

    private static Task<HttpResponseMessage> AddMemberAsync(HttpClient desk, object person) =>
        desk.PostAsJsonAsync("api/v1/identity/users/staff-create", person);

    private static async Task<string?> RefusalAsync(HttpResponseMessage response)
    {
        response.StatusCode.Should().Be(HttpStatusCode.Forbidden, $"{response.RequestMessage!.RequestUri}");
        return JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement
            .GetProperty("errors")[0].GetProperty("code").GetString();
    }

    private HttpClient CoachClient(GymRegistration gym) =>
        ClientFor(new AccessTokenClaims(Guid.NewGuid(), "coach@test.com", "trainer")
        {
            GymId = gym.GymId, SchemaPrefix = gym.SchemaPrefix, PrincipalType = "Trainer",
        });

    [Fact]
    public async Task A_suspended_gym_sells_nothing_and_logs_nothing_until_it_is_let_back_in()
    {
        var owner = Guid.NewGuid();
        var gym = await OpenGymAsync("Not Paying", owner);
        var desk = StaffClient(gym);
        await DataAsync(await TakePaymentAsync(desk, gym));

        (await AsAdminAsync(gym, "suspend")).EnsureSuccessStatusCode();

        (await RefusalAsync(await TakePaymentAsync(desk, gym))).Should().Be("GYM_SUSPENDED");
        (await RefusalAsync(await AddMemberAsync(desk, NewPerson()))).Should().Be("GYM_SUSPENDED");
        (await RefusalAsync(await CoachClient(gym).PostAsJsonAsync("api/v1/scheduling/sessions/quick-log", new { memberId = Guid.NewGuid() })))
            .Should().Be("GYM_SUSPENDED");
        (await RefusalAsync(await OwnerClient(owner).PutAsJsonAsync($"api/v1/gyms/{gym.GymId}", new { name = "Renamed" })))
            .Should().Be("GYM_SUSPENDED", "the owner has not picked the gym, the address names it");

        (await AsAdminAsync(gym, "reactivate")).EnsureSuccessStatusCode();

        await DataAsync(await TakePaymentAsync(desk, gym));
    }

    [Fact]
    public async Task A_suspended_gym_still_sees_its_numbers_and_its_people_keep_their_own_accounts()
    {
        var gym = await OpenGymAsync();
        (await AsAdminAsync(gym, "suspend")).EnsureSuccessStatusCode();

        await GetDataAsync(StaffClient(gym), $"api/v1/gyms/{gym.GymId}/members?page=1&pageSize=10");
        var consent = await StaffClient(gym).PostAsJsonAsync("api/v1/identity/consent", new { consentType = "Marketing", isGranted = false });
        consent.StatusCode.Should().NotBe(HttpStatusCode.Forbidden);
        (await CoachClient(gym).PutAsync("api/v1/communication/notifications/read-all", null)).StatusCode.Should().Be(HttpStatusCode.NoContent);
    }

    [Fact]
    public async Task One_gyms_suspension_does_not_touch_another_gym()
    {
        var (suspended, working) = (await OpenGymAsync(), await OpenGymAsync());
        (await AsAdminAsync(suspended, "suspend")).EnsureSuccessStatusCode();

        await DataAsync(await TakePaymentAsync(StaffClient(working), working));
    }

    [Theory]
    [InlineData("support")]
    [InlineData("analyst")]
    public async Task Support_and_analysts_change_nothing_inside_a_gym_either(string adminRole)
    {
        var gym = await OpenGymAsync();
        var support = ClientFor(new AccessTokenClaims(Guid.NewGuid(), "support@test.com", "admin") { AdminRole = adminRole, PrincipalType = "PlatformAdmin" });
        var url = $"api/v1/gyms/{gym.GymId}";

        (await RefusalAsync(await support.PostAsync($"{url}/members/{Guid.NewGuid()}/freeze", null))).Should().Be("FORBIDDEN");
        (await RefusalAsync(await support.PostAsync($"{url}/trainers/{Guid.NewGuid()}/reject", null))).Should().Be("FORBIDDEN");
        (await RefusalAsync(await support.DeleteAsync($"{url}/classes/{Guid.NewGuid()}"))).Should().Be("FORBIDDEN");
        (await RefusalAsync(await support.PutAsJsonAsync($"{url}/session-policy", new { cancellationWindowHours = 1 }))).Should().Be("FORBIDDEN");

        await GetDataAsync(support, $"{url}/members?page=1&pageSize=10");
        (await AdminClient().PostAsync($"{url}/members/{Guid.NewGuid()}/freeze", null)).StatusCode.Should().NotBe(HttpStatusCode.Forbidden);
    }

    // The account was made before the gym said no, so the same phone was "already used" once the gym was open again.
    [Fact]
    public async Task Someone_reception_could_not_add_while_it_was_suspended_can_be_added_after()
    {
        var (gym, sara) = (await OpenGymAsync(), NewPerson());
        (await AsAdminAsync(gym, "suspend")).EnsureSuccessStatusCode();
        (await AddMemberAsync(StaffClient(gym), sara)).IsSuccessStatusCode.Should().BeFalse();

        (await AsAdminAsync(gym, "reactivate")).EnsureSuccessStatusCode();

        await DataAsync(await AddMemberAsync(StaffClient(gym), sara));
    }
}
