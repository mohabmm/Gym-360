using System.Net;
using GymApp.Tests.Integration.Access;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>W-23: the income tab of a gym on the admin site was refused to everybody who can open it.</summary>
public sealed class GymIncomeForThePlatformTests : HardTenancyTest
{
    public GymIncomeForThePlatformTests(HardTenancyWebAppFactory factory) : base(factory) { }

    [Theory]
    [InlineData("super_admin")]
    [InlineData("support")]
    public async Task The_platforms_people_read_the_payments_of_the_gym_they_opened_and_of_no_other(string role)
    {
        var (first, opened) = (await OpenGymAsync("First"), await OpenGymAsync("Opened"));
        await Factory.SaveAsync(first, BillingRecords.Payment(first, 111m));
        await Factory.SaveAsync(opened, BillingRecords.Payment(opened, 700m));
        var admin = ClientFor(SignedIn.Platform(role));

        var page = await GetDataAsync(admin, $"api/v1/billing/payments?gymId={opened.GymId}&page=1&pageSize=20");

        page.GetProperty("items").EnumerateArray().Select(p => p.GetProperty("amount").GetDecimal()).Should().Equal(700m);
        (await ClientFor(SignedIn.Member(Guid.NewGuid())).GetAsync($"api/v1/billing/payments?gymId={opened.GymId}&page=1&pageSize=20"))
            .StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }
}
