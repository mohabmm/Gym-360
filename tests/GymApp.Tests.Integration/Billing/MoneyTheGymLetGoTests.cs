using System.Net;
using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// The gym may give back more than the sessions nobody took: that is its own good will, not a debt of
/// the member's which nobody could ever close. Who did not pay for the sessions taken still owes them.
/// </summary>
public sealed class MoneyTheGymLetGoTests : DeskSalesTest
{
    private const string Packages = "api/v1/billing/packages";

    public MoneyTheGymLetGoTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    /// <summary>Ten sessions for 2,000, three taken (600).</summary>
    private sealed record Case(decimal Paid, decimal GivenBack);

    private async Task<string> CancelledAsync(Case money)
    {
        var id = (await Desk.CreateAsync($"{Packages}/quick-assign", new
        {
            gymId = GymId, trainerId = Coach, memberId = Member, sessionCount = 10, totalPrice = 2000m, paymentMethod = "Cash", paidAmount = money.Paid,
        })).GetGuid();
        for (var i = 0; i < 3; i++)
            await EditPackageAsync(id, p => p.UseSession(Guid.NewGuid()));
        await Desk.PostAsync($"{Packages}/{id}/cancel", new
        {
            reason = "زعلان وعايزين نراضيه", givenBack = money.GivenBack, paymentMethod = "Cash", paymentId = Guid.NewGuid(), sessionsLeft = 7,
        }).ShouldBeAsync(HttpStatusCode.OK);
        return $"{Packages}/{id}";
    }

    private async Task ShouldBeAsync(string state, params (string Field, decimal Amount)[] amounts)
    {
        var package = (await PackagesAsync()).Single();
        package.GetProperty("moneyState").GetString().Should().Be(state);
        amounts.Select(a => (a.Field, package.GetProperty(a.Field).GetDecimal())).Should().Equal(amounts);
        (await Desk.ReadAsync($"{Packages}?owes=true")).GetArrayLength().Should().Be(state == "Paid" ? 0 : 1);
    }

    [Fact]
    public async Task Everything_given_back_leaves_no_debt_and_says_what_the_gym_let_go()
    {
        await CancelledAsync(new(Paid: 2000m, GivenBack: 2000m));

        await ShouldBeAsync("Paid", ("paidAmount", 0m), ("amountDue", 0m), ("takenValue", 600m), ("forgivenAmount", 600m));
    }

    [Fact]
    public async Task A_part_of_the_sessions_taken_given_back_lowers_what_is_charged_to_what_the_gym_kept()
    {
        var package = await CancelledAsync(new(Paid: 2000m, GivenBack: 1400m));
        await ShouldBeAsync("Paid", ("amountDue", 600m), ("forgivenAmount", 0m));

        await Desk.CreateAsync($"{package}/refunds", new { paymentId = Guid.NewGuid(), amount = 200m, paymentMethod = "Cash" });

        await ShouldBeAsync("Paid", ("paidAmount", 400m), ("amountDue", 400m), ("forgivenAmount", 200m));
    }

    [Fact]
    public async Task Who_did_not_pay_for_the_sessions_taken_still_owes_exactly_that()
    {
        await CancelledAsync(new(Paid: 500m, GivenBack: 0m));

        await ShouldBeAsync("PartPaid", ("paidAmount", 500m), ("amountDue", 600m), ("forgivenAmount", 0m));
    }

    // 100 was still owed; 200 more given back is good will, and the 100 stays to be paid.
    [Fact]
    public async Task Good_will_does_not_wipe_out_what_was_never_paid()
    {
        var package = await CancelledAsync(new(Paid: 500m, GivenBack: 200m));
        await ShouldBeAsync("PartPaid", ("paidAmount", 300m), ("amountDue", 400m), ("forgivenAmount", 200m));

        await Desk.CreateAsync($"{package}/payments", new { paymentId = Guid.NewGuid(), amount = 100m, paymentMethod = "Cash" });

        await ShouldBeAsync("Paid", ("paidAmount", 400m), ("amountDue", 400m));
    }

    private Task<HttpResponseMessage> OlderVoidAsync(JsonElement payment) =>
        Desk.PostAsync($"api/v1/billing/payments/{payment.GetProperty("id").GetGuid()}/void", new { reason = "غلط" });

    [Fact]
    public async Task The_older_void_does_not_take_off_money_that_was_already_given_back()
    {
        var package = await CancelledAsync(new(Paid: 2000m, GivenBack: 1400m));
        var history = (await Desk.ReadAsync($"{package}/payments")).EnumerateArray().ToLookup(p => p.GetProperty("isGivenBack").GetBoolean());

        var refused = await OlderVoidAsync(history[false].Single());

        refused.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await refused.ErrorCodeAsync()).Should().Be("Billing.MoneyGivenBack.Conflict");
        await ShouldBeAsync("Paid", ("paidAmount", 600m));

        await OlderVoidAsync(history[true].Single()).ShouldBeAsync(HttpStatusCode.NoContent);
        await OlderVoidAsync(history[false].Single()).ShouldBeAsync(HttpStatusCode.NoContent);
        await ShouldBeAsync("NotPaid", ("paidAmount", 0m), ("amountDue", 600m));
    }
}
