using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Billing;

/// <summary>The lists reception works from: whose package ended without a new one, and who left owing.</summary>
public sealed class WhoToCallIntegrationTests : DeskSalesTest
{
    private const string Finished = "api/v1/billing/packages/finished";

    public WhoToCallIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    /// <summary>One session, unpaid, unless said otherwise.</summary>
    private async Task<Guid> SellAsync(decimal? price = 300m, int sessions = 1) =>
        (await Desk.CreateAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId = GymId, trainerId = Coach, memberId = Member, sessionCount = sessions, totalPrice = price, notPaidYet = true,
        })).GetGuid();

    private Task TrainAsync(Guid package) => EditPackageAsync(package, p => p.UseSession(Guid.NewGuid()));

    private async Task<List<Guid>> ToCallAsync() => (await Desk.ReadAsync(Finished)).Column<Guid>("memberId");

    [Fact]
    public async Task Who_used_up_a_paid_package_is_on_the_list_until_the_next_one_is_sold()
    {
        var package = await SellAsync();
        (await ToCallAsync()).Should().BeEmpty();

        await TrainAsync(package);
        (await ToCallAsync()).Should().Equal(Member);

        await SellAsync(price: 900m, sessions: 4);
        (await ToCallAsync()).Should().BeEmpty();
    }

    [Fact]
    public async Task Free_sessions_that_ended_are_not_a_package_to_renew()
    {
        await TrainAsync(await SellAsync(price: null));

        (await ToCallAsync()).Should().BeEmpty();
    }

    [Fact]
    public async Task Who_left_the_gym_is_not_called_and_what_they_owe_is_still_found()
    {
        await TrainAsync(await SellAsync());
        await Owner.DeleteAsync($"api/v1/gyms/{GymId}/members/{Member}").DataAsync();

        (await ToCallAsync()).Should().BeEmpty();
        // Older apps open the person's page from this list, and there is none any more.
        (await Desk.ReadAsync("api/v1/billing/packages?owes=true")).GetArrayLength().Should().Be(0);
        var debt = (await Desk.ReadAsync("api/v1/billing/packages?owes=true&withLeft=true")).EnumerateArray().Single();
        debt.GetProperty("memberLeft").GetBoolean().Should().BeTrue();
        debt.GetProperty("totalPrice").GetDecimal().Should().Be(300m);
    }

    [Fact]
    public async Task The_list_says_when_the_package_ended()
    {
        var package = await SellAsync();
        await TrainAsync(package);

        var row = (await Desk.ReadAsync(Finished))[0];

        row.GetProperty("packageId").GetGuid().Should().Be(package);
        row.GetProperty("daysSinceFinished").GetInt32().Should().Be(0);
        row.GetProperty("memberPhone").ValueKind.Should().BeOneOf(JsonValueKind.String, JsonValueKind.Null);
        (await PackagesAsync()).Single().GetProperty("finishedAt").ValueKind.Should().Be(JsonValueKind.String);
    }
}
