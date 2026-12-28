using System.Net;
using System.Net.Http.Json;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Authentication;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>
/// Nobody who works at a gym is stuck outside with a forgotten password: the owner helps the staff, a
/// manager the receptionists, the super admin the owners. And members read when it was done to them.
/// </summary>
public sealed class ForgottenPasswordsTests : HardTenancyTest
{
    public ForgottenPasswordsTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private sealed record Account(Guid Id, string Email, string Password);

    private HttpClient OwnerAt(GymRegistration gym) =>
        ClientFor(new AccessTokenClaims(gym.OwnerId, "owner@test.com", "gym_owner")
        {
            GymId = gym.GymId, SchemaPrefix = gym.SchemaPrefix, StaffRole = "owner", PrincipalType = "Owner",
        });

    private async Task<Account> HireAsync(GymRegistration gym, string job)
    {
        var email = $"p-{Guid.NewGuid():N}@test.com";
        var hired = await DataAsync(await OwnerAt(gym).PostAsJsonAsync($"api/v1/gyms/{gym.GymId}/staff/create",
            new { email, firstName = "Mona", lastName = "Desk", phone = AccountSeed.NewPhone(), staffSubRole = job }));
        return new Account(hired.GetProperty("userId").GetGuid(), email, hired.GetProperty("initialPassword").GetString()!);
    }

    private async Task<HttpClient> SignInAsync(string email, string password)
    {
        var client = Factory.CreateClient();
        var session = await DataAsync(await client.PostAsJsonAsync("api/v1/identity/login", new { email, password }));
        client.DefaultRequestHeaders.Authorization = new("Bearer", session.GetProperty("accessToken").GetString());
        return client;
    }

    private static Task<HttpResponseMessage> GiveAsync(HttpClient giver, Guid person) =>
        giver.PostAsJsonAsync($"api/v1/identity/users/{person}/first-password", new { });

    private async Task SignsInWithAsync(HttpResponseMessage given)
    {
        var login = await DataAsync(given);
        await SignInAsync(login.GetProperty("email").GetString()!, login.GetProperty("initialPassword").GetString()!);
    }

    [Fact]
    public async Task The_owner_helps_any_of_the_staff_and_a_manager_only_the_receptionists()
    {
        var gym = await OpenGymAsync();
        var (manager, colleague, desk) = (await HireAsync(gym, "Manager"), await HireAsync(gym, "Manager"), await HireAsync(gym, "Receptionist"));
        var (asManager, asDesk) = (await SignInAsync(manager.Email, manager.Password), await SignInAsync(desk.Email, desk.Password));

        (await GiveAsync(asManager, colleague.Id)).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await GiveAsync(asManager, manager.Id)).StatusCode.Should().Be(HttpStatusCode.NotFound, "their own is changed in settings, with the current one");
        (await GiveAsync(asDesk, manager.Id)).StatusCode.Should().Be(HttpStatusCode.NotFound);
        await SignsInWithAsync(await GiveAsync(asManager, desk.Id));
        await SignsInWithAsync(await GiveAsync(OwnerAt(gym), manager.Id));
    }

    [Fact]
    public async Task The_super_admin_helps_an_owner_and_nobody_else()
    {
        var gym = await OpenGymAsync();
        var owner = await AccountSeed.CreateAsync(Factory.Services, UserRole.GymOwner);
        var desk = await HireAsync(gym, "Receptionist");
        Task<HttpResponseMessage> AsAdminAsync(Guid person) => AdminClient().PostAsync($"api/v1/admin/users/{person}/first-password", null);

        await SignsInWithAsync(await AsAdminAsync(owner.Id));
        (await AsAdminAsync(desk.Id)).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await OwnerAt(gym).PostAsync($"api/v1/admin/users/{owner.Id}/first-password", null)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task A_member_reads_in_the_app_that_reception_gave_them_a_new_password()
    {
        var gym = await OpenGymAsync();
        var member = await DataAsync(await StaffClient(gym).PostAsJsonAsync("api/v1/identity/users/staff-create", new
        {
            firstName = "Sara", lastName = "Member", phone = AccountSeed.NewPhone(), email = $"p-{Guid.NewGuid():N}@test.com",
        }));

        var given = await DataAsync(await GiveAsync(StaffClient(gym), member.GetProperty("userId").GetGuid()));
        await RunJobAsync("ProcessOutboxMessagesJob");

        var app = await SignInAsync(given.GetProperty("email").GetString()!, given.GetProperty("initialPassword").GetString()!);
        var notices = (await GetDataAsync(app, "api/v1/communication/notifications?page=1&pageSize=5")).GetProperty("items");
        notices.EnumerateArray().Select(n => n.GetProperty("title").GetString()).Should().Contain("كلمة مرور جديدة");
        notices.ToString().Should().NotContain(given.GetProperty("initialPassword").GetString()!);
    }
}
