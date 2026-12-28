using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.Tenancy;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>Who can see which gym, on a server where every gym has its own tables.</summary>
public sealed class GymsKeptApartTests : HardTenancyTest
{
    private const string AnyDates = "from=2020-01-01&to=2035-01-01&page=1&pageSize=50";

    public GymsKeptApartTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private static string PaymentsOf(GymRegistration gym) => $"api/v1/billing/payments?gymId={gym.GymId}&{AnyDates}";

    private async Task TakePaymentAsync(HttpClient desk, GymRegistration gym, decimal amount) =>
        await DataAsync(await desk.PostAsJsonAsync("api/v1/billing/payments", new
        {
            gymId = gym.GymId,
            memberId = (await AddMembersAsync(gym, 1)).Single(),
            amount,
            paymentMethod = "Cash",
            purpose = "Membership",
        }));

    private static IEnumerable<decimal> Amounts(JsonElement payments) =>
        payments.GetProperty("items").EnumerateArray().Select(p => p.GetProperty("amount").GetDecimal());

    private static async Task AssertRefusedAsync(HttpResponseMessage response, HttpStatusCode status, string code)
    {
        response.StatusCode.Should().Be(status);
        var error = JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement.GetProperty("errors")[0];
        error.GetProperty("code").GetString().Should().Be(code);
    }

    [Fact]
    public async Task Two_gyms_never_see_each_others_payments()
    {
        var (mine, other) = (await OpenGymAsync(), await OpenGymAsync());
        var (myDesk, otherDesk) = (StaffClient(mine), StaffClient(other));
        await TakePaymentAsync(myDesk, mine, 700m);
        await TakePaymentAsync(otherDesk, other, 900m);

        Amounts(await GetDataAsync(myDesk, PaymentsOf(mine))).Should().Equal(700m);
        Amounts(await GetDataAsync(otherDesk, PaymentsOf(other))).Should().Equal(900m);
        // Asking for the other gym by its id from my gym's desk shows nothing of it.
        Amounts(await GetDataAsync(myDesk, PaymentsOf(other))).Should().BeEmpty();
    }

    // The next gym got the deleted one's tables' name, and a phone still signed in to the deleted gym
    // read the new gym's payments for up to an hour.
    [Fact]
    public async Task Staff_of_a_deleted_gym_do_not_end_up_inside_the_gym_opened_after_it()
    {
        var gone = await OpenGymAsync("Closed Gym");
        var stillSignedIn = StaffClient(gone);
        (await AdminClient().DeleteAsync($"api/v1/admin/gyms/{gone.GymId}")).EnsureSuccessStatusCode();
        var next = await OpenGymAsync("Next Gym");
        await TakePaymentAsync(StaffClient(next), next, 900m);

        var answer = await stillSignedIn.GetAsync(PaymentsOf(next));

        (await answer.Content.ReadAsStringAsync()).Should().NotContain("900");
        next.SchemaPrefix.Should().NotBe(gone.SchemaPrefix);
    }

    [Fact]
    public async Task Staff_who_open_another_gyms_page_are_refused()
    {
        var (mine, other) = (await OpenGymAsync(), await OpenGymAsync());

        await AssertRefusedAsync(
            await StaffClient(mine).GetAsync($"api/v1/gyms/{other.GymId}"),
            HttpStatusCode.Forbidden, "AUTH.CROSS_GYM_FORBIDDEN");
        await GetDataAsync(StaffClient(mine), $"api/v1/gyms/{mine.GymId}");
    }

    [Fact]
    public async Task An_owner_opens_only_the_gyms_they_own()
    {
        var owner = Guid.NewGuid();
        var (mine, other) = (await OpenGymAsync("My Gym", owner), await OpenGymAsync("Other Gym"));

        (await GetDataAsync(OwnerClient(owner), $"api/v1/gyms/{mine.GymId}")).GetProperty("name").GetString().Should().Be("My Gym");
        await AssertRefusedAsync(
            await OwnerClient(owner).GetAsync($"api/v1/gyms/{other.GymId}"), HttpStatusCode.NotFound, "GYM_NOT_FOUND");
    }

    // Gyms moved over from the old database name the owner's record, not their sign-in.
    [Fact]
    public async Task An_owner_known_by_their_owner_record_opens_their_gym()
    {
        var ownerRecord = Guid.NewGuid();
        var gym = await OpenGymAsync("Old Gym", ownerRecord);

        var opened = await GetDataAsync(OwnerClient(Guid.NewGuid(), ownerRecord), $"api/v1/gyms/{gym.GymId}");

        opened.GetProperty("name").GetString().Should().Be("Old Gym");
    }

    [Fact]
    public async Task The_platform_admin_opens_every_gym_and_gets_that_gyms_data()
    {
        var (first, second) = (await OpenGymAsync("First Opened"), await OpenGymAsync("Second Opened"));

        foreach (var gym in new[] { first, second })
            (await GetDataAsync(AdminClient(), $"api/v1/gyms/{gym.GymId}")).GetProperty("name").GetString().Should().Be(gym.Name);
    }

    [Fact]
    public async Task A_visitor_with_no_account_is_told_to_sign_in_not_shown_an_error()
    {
        var gym = await OpenGymAsync();

        (await Factory.CreateClient().GetAsync(PaymentsOf(gym))).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    // Members join by the gym's code. Gyms from before the code was kept in the shared list are looked up in their own tables.
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task A_gym_is_found_by_its_code_however_it_is_typed(bool codeOnlyInItsOwnTables)
    {
        await OpenGymAsync();
        var gym = await OpenGymAsync();
        if (codeOnlyInItsOwnTables)
            await SqlAsync($"UPDATE gyms_registry.gyms SET GymCode = NULL WHERE GymId = '{gym.GymId}'");
        using var scope = Factory.Services.CreateScope();
        var registry = scope.ServiceProvider.GetRequiredService<IGymRegistry>();

        (await registry.FindByCodeAsync($" {gym.GymCode!.ToLowerInvariant()} "))!.GymId.Should().Be(gym.GymId);
        (await registry.FindByCodeAsync("??????")).Should().BeNull();
        (await registry.FindByCodeAsync(" ")).Should().BeNull();
        await SqlAsync($"UPDATE gyms_registry.gyms SET Status = 'Suspended' WHERE GymId = '{gym.GymId}'");
        (await registry.FindByCodeAsync(gym.GymCode)).Should().BeNull("a closed gym takes no new members");
    }
}
