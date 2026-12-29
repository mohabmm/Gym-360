using System.Net;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// A gym that sells packages and has the income reports switched off, as every gym today: the money of
/// a package is still written down, all at once or in parts, and a mistake in it can be put right.
/// </summary>
public sealed class PackageMoneyAtTheDeskTests : DeskSalesTest
{
    private const string AnySize = "api/v1/billing/packages/quick-assign";

    public PackageMoneyAtTheDeskTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    protected override string Preset => FeatureRegistry.PtModulePreset;

    private static object Received(decimal amount, Guid? number = null, decimal? paidBefore = null) =>
        new { paymentId = number ?? Guid.NewGuid(), amount, paymentMethod = "Cash", paidBefore };

    private static string PaymentsOf(Guid package) => $"api/v1/billing/packages/{package}/payments";

    /// <summary>Twelve sessions for 3,000 that are still to be paid, unless said otherwise.</summary>
    private async Task<Guid> SellAsync(string? paymentMethod = null, decimal? paidAmount = null) =>
        (await Desk.CreateAsync(AnySize, new
        {
            gymId = GymId, trainerId = Coach, memberId = Member, sessionCount = 12, totalPrice = 3000m,
            paymentMethod, paidAmount, notPaidYet = paymentMethod is null,
        })).GetGuid();

    private async Task<(string? State, decimal Paid)> MoneyAsync()
    {
        var package = (await PackagesAsync()).Single();
        return (package.GetProperty("moneyState").GetString(), package.GetProperty("paidAmount").GetDecimal());
    }

    private async Task<List<JsonElement>> HistoryAsync(Guid package) =>
        (await Desk.ReadAsync(PaymentsOf(package))).EnumerateArray().ToList();

    [Fact]
    public async Task Reception_writes_down_the_money_of_a_package_in_parts_until_nothing_is_owed()
    {
        var package = await SellAsync();

        await Desk.CreateAsync(PaymentsOf(package), Received(1000m));
        (await MoneyAsync()).Should().Be(("PartPaid", 1000m));

        await Desk.CreateAsync(PaymentsOf(package), Received(2000m));
        (await MoneyAsync()).Should().Be(("Paid", 3000m));
        (await Desk.ReadAsync("api/v1/billing/packages?owes=true")).GetArrayLength().Should().Be(0);
    }

    [Theory]
    [InlineData("Manager")]
    [InlineData("Receptionist")]
    public async Task Everyone_at_the_desk_may_receive_money(string role)
    {
        var package = await SellAsync();

        await InTheGym(Staff(role)).CreateAsync(PaymentsOf(package), Received(3000m));

        (await MoneyAsync()).Should().Be(("Paid", 3000m));
    }

    [Fact]
    public async Task The_owner_may_receive_money_and_a_coach_may_not()
    {
        var package = await SellAsync();

        await Owner.CreateAsync(PaymentsOf(package), Received(500m));
        var coach = await InTheGym(CreateTrainerClient(Coach, GymId)).PostAsync(PaymentsOf(package), Received(500m));

        coach.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await MoneyAsync()).Should().Be(("PartPaid", 500m));
    }

    [Fact]
    public async Task Part_of_the_price_is_paid_when_the_package_is_sold()
    {
        await SellAsync("Cash", paidAmount: 1200m);

        (await MoneyAsync()).Should().Be(("PartPaid", 1200m));
    }

    [Fact]
    public async Task Part_of_the_price_is_paid_when_a_package_from_the_list_is_sold()
    {
        // The gym's own offer: 12 sessions for 2,000.
        var offer = await TwelveSessionsFor2000Async();
        await Desk.CreateAsync("api/v1/billing/packages/assign", new
        {
            gymId = GymId, trainerId = Coach, memberId = Member, templateId = offer, paymentMethod = "Card", paidAmount = 700m,
        });

        (await MoneyAsync()).Should().Be(("PartPaid", 700m));
    }

    [Fact]
    public async Task A_sale_paid_with_more_than_its_price_is_refused_and_not_sold()
    {
        var refused = Desk.PostAsync(AnySize, new
        {
            gymId = GymId, trainerId = Coach, memberId = Member, sessionCount = 12, totalPrice = 3000m, paymentMethod = "Cash", paidAmount = 30000m,
        });

        (await refused.ErrorCodeAsync()).Should().Be("Billing.PaidMoreThanOwed");
        (await PackagesAsync()).Should().BeEmpty();
    }

    [Fact]
    public async Task The_same_money_sent_twice_is_counted_once()
    {
        var package = await SellAsync();
        var money = Received(1000m, Guid.NewGuid());

        await Task.WhenAll(Enumerable.Range(0, 4).Select(_ => Desk.CreateAsync(PaymentsOf(package), money)));

        (await MoneyAsync()).Should().Be(("PartPaid", 1000m));
    }

    // The answer was lost, the window was closed and opened again: it still shows nothing paid.
    [Fact]
    public async Task Money_received_on_an_old_page_is_not_added_to_money_the_page_does_not_know_about()
    {
        var package = await SellAsync();
        await Desk.CreateAsync(PaymentsOf(package), Received(1000m, paidBefore: 0m));

        var again = await Desk.PostAsync(PaymentsOf(package), Received(1000m, paidBefore: 0m));

        again.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await MoneyAsync()).Should().Be(("PartPaid", 1000m));
    }

    [Theory]
    [InlineData(3000.01)]
    [InlineData(0)]
    [InlineData(-5)]
    public async Task Money_that_cannot_be_right_is_refused(decimal amount)
    {
        var package = await SellAsync();

        var refused = await Desk.PostAsync(PaymentsOf(package), Received(amount));

        refused.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await MoneyAsync()).Should().Be(("NotPaid", 0m));
    }

    [Fact]
    public async Task A_payment_written_down_wrongly_is_put_right_and_both_stay_in_the_history_with_the_reason()
    {
        var package = await SellAsync();
        var wrong = (await Desk.CreateAsync(PaymentsOf(package), Received(3000m))).GetGuid();

        await Desk.CreateAsync($"{PaymentsOf(package)}/{wrong}/correct", new
        {
            reason = "كتبنا 3000 بدل 300", amount = 300m, paymentMethod = "Card", paymentId = Guid.NewGuid(),
        });

        (await MoneyAsync()).Should().Be(("PartPaid", 300m));
        var history = await HistoryAsync(package);
        history.Select(p => (p.GetProperty("amount").GetDecimal(), p.GetProperty("paymentMethod").GetString(), p.GetProperty("status").GetString()))
            .Should().BeEquivalentTo(new[] { (300m, "Card", "Completed"), (3000m, "Cash", "Voided") });
        var cancelled = history.Single(p => p.GetProperty("status").GetString() == "Voided");
        cancelled.GetProperty("voidReason").GetString().Should().Be("كتبنا 3000 بدل 300");
        cancelled.GetProperty("voidedAt").ValueKind.Should().Be(JsonValueKind.String);
    }

    [Fact]
    public async Task A_payment_that_never_happened_is_taken_off_and_the_whole_price_is_owed_again()
    {
        var package = await SellAsync("Cash");
        var payment = (await HistoryAsync(package)).Single().GetProperty("id").GetGuid();

        await Desk.PostAsync($"{PaymentsOf(package)}/{payment}/correct", new { reason = "لسه ما دفعش" }).DataAsync();

        (await MoneyAsync()).Should().Be(("NotPaid", 0m));
    }

    [Fact]
    public async Task A_correction_sent_twice_is_one_correction()
    {
        var package = await SellAsync();
        var wrong = (await Desk.CreateAsync(PaymentsOf(package), Received(3000m))).GetGuid();
        var right = new { reason = "المبلغ غلط", amount = 1300m, paymentMethod = "Cash", paymentId = Guid.NewGuid() };

        await Desk.PostAsync($"{PaymentsOf(package)}/{wrong}/correct", right);
        await Desk.PostAsync($"{PaymentsOf(package)}/{wrong}/correct", right).DataAsync();

        (await MoneyAsync()).Should().Be(("PartPaid", 1300m));
        (await HistoryAsync(package)).Should().HaveCount(2);
    }

    [Fact]
    public async Task Income_reports_stay_closed_for_a_gym_that_did_not_switch_them_on()
    {
        var income = await Owner.GetAsync("api/v1/billing/revenue");
        var allPayments = await Desk.GetAsync("api/v1/billing/payments?page=1&pageSize=20");

        income.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        allPayments.StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }
}
