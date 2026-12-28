using System.Net.Http.Json;
using GymApp.Common.Application.Tenancy;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>The platform suspends a gym (it did not pay) and opens it again later.</summary>
public sealed class SuspendedGymTests : HardTenancyTest
{
    public SuspendedGymTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private async Task<HttpResponseMessage> AddAsync(GymRegistration gym, string kind, string phone) =>
        await StaffClient(gym).PostAsJsonAsync($"api/v1/identity/users/{kind}", new
        {
            firstName = "Sara", lastName = "Adel", phone, email = $"{phone.TrimStart('+')}@test.local",
        });

    private async Task SetAsync(GymRegistration gym, string state, object body) =>
        (await AdminClient().PostAsJsonAsync($"api/v1/admin/gyms/{gym.GymId}/{state}", body)).EnsureSuccessStatusCode();

    // The account was made before the gym said no, so the same phone was "already used" once the gym was open again.
    [Fact]
    public async Task Someone_reception_could_not_add_while_it_was_suspended_can_be_added_after()
    {
        var (gym, phone) = (await OpenGymAsync(), AccountSeed.NewPhone());
        await SetAsync(gym, "suspend", new { reason = "Did not pay" });
        (await AddAsync(gym, "staff-create", phone)).IsSuccessStatusCode.Should().BeFalse();

        await SetAsync(gym, "reactivate", new { });

        await DataAsync(await AddAsync(gym, "staff-create", phone));
    }
}
