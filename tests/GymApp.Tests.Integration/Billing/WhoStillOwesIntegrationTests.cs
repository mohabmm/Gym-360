using System.Net;
using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// The desk sees next to every package what was paid of its price, so nobody pays twice and the
/// owner sees who still owes. A package nobody wrote anything about is not called a debt.
/// </summary>
public sealed class WhoStillOwesIntegrationTests : DeskSalesTest
{
    private const string AnySize = "api/v1/billing/packages/quick-assign";
    private const string WhoOwes = "api/v1/billing/packages?owes=true";

    public WhoStillOwesIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    /// <summary>Twelve sessions for 3,000, unless said otherwise.</summary>
    public sealed record Sale
    {
        public int SessionCount { get; init; } = 12;
        public decimal? TotalPrice { get; init; } = 3000m;
        public string? PaymentMethod { get; init; }
        public bool? NotPaidYet { get; init; }
    }

    private async Task<Guid> SellAsync(Sale sale) =>
        (await Desk.CreateAsync(AnySize, new
        {
            gymId = GymId, trainerId = Coach, memberId = Member, sale.SessionCount, sale.TotalPrice, sale.PaymentMethod, sale.NotPaidYet,
        })).GetGuid();

    private Task<JsonElement> PayForAsync(Guid package, decimal amount) =>
        Desk.CreateAsync("api/v1/billing/payments", new
        {
            gymId = GymId, memberId = Member, amount, paymentMethod = "Cash", purpose = "SessionPackage", referenceId = package,
        });

    private async Task<(string? State, decimal Paid)> MoneyAsync() => MoneyOf((await PackagesAsync()).Single());

    private static (string? State, decimal Paid) MoneyOf(JsonElement package) =>
        (package.GetProperty("moneyState").GetString(), package.GetProperty("paidAmount").GetDecimal());

    [Fact]
    public async Task A_package_shows_what_was_paid_of_its_price_until_it_is_all_paid()
    {
        var package = await SellAsync(new Sale { NotPaidYet = true });
        (await MoneyAsync()).Should().Be(("NotPaid", 0m));

        await PayForAsync(package, 1000m);
        (await MoneyAsync()).Should().Be(("PartPaid", 1000m));

        await PayForAsync(package, 2000m);
        (await MoneyAsync()).Should().Be(("Paid", 3000m));
    }

    // Phones not updated yet, and every sale before today, say nothing about the money.
    public static readonly TheoryData<Sale, (string?, decimal)> Known = new()
    {
        { new Sale(), ("NotRecorded", 0m) },
        { new Sale { PaymentMethod = "Cash" }, ("Paid", 3000m) },
        { new Sale { TotalPrice = null }, ("Free", 0m) },
    };

    [Theory]
    [MemberData(nameof(Known))]
    public async Task Only_what_is_known_is_said_about_the_money(Sale sale, (string?, decimal) money)
    {
        await SellAsync(sale);

        (await MoneyAsync()).Should().Be(money);
        (await Desk.ReadAsync(WhoOwes)).GetArrayLength().Should().Be(0);
    }

    [Fact]
    public async Task A_payment_the_owner_cancelled_is_owed_again()
    {
        await SellAsync(new Sale { PaymentMethod = "Cash" });
        var payment = (await Desk.ReadAsync($"api/v1/billing/members/{Member}/payments"))[0].GetProperty("id").GetGuid();

        await Owner.PostAsync($"api/v1/billing/payments/{payment}/void", new { reason = "Typed twice" })
            .DataAsync();

        (await MoneyAsync()).Should().Be(("NotPaid", 0m));
    }

    // She trained all her sessions and never paid: she is exactly who the owner looks for.
    [Fact]
    public async Task Who_still_owes_is_listed_also_after_the_last_session()
    {
        var owed = await SellAsync(new Sale { NotPaidYet = true, SessionCount = 1 });
        await SellAsync(new Sale { TotalPrice = 500m, PaymentMethod = "Cash" });
        await EditPackageAsync(owed, p => p.UseSession(Guid.NewGuid()));

        var debts = await Desk.ReadAsync(WhoOwes);

        debts.Column<Guid>("id").Should().Equal(owed);
        debts[0].GetProperty("status").GetString().Should().Be("Exhausted");
    }

    [Fact]
    public async Task A_coach_is_not_told_what_the_client_paid()
    {
        await SellAsync(new Sale { PaymentMethod = "Cash" });
        var coach = InTheGym(CreateTrainerClient(Coach, GymId));

        foreach (var url in new[] { "api/v1/billing/packages", WhoOwes, "api/v1/billing/packages/my-clients" })
        {
            var package = (await coach.ReadAsync(url)).EnumerateArray().Single();
            package.GetProperty("moneyState").ValueKind.Should().Be(JsonValueKind.Null, url);
            package.GetProperty("paidAmount").ValueKind.Should().Be(JsonValueKind.Null, url);
        }
    }
}
