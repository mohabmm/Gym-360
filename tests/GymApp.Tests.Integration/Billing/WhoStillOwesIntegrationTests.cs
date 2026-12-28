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

    private async Task<Guid> SellAsync(decimal? totalPrice = 3000m, string? paymentMethod = null, bool? notPaidYet = null, int sessionCount = 12) =>
        (await Desk.CreateAsync(AnySize, new
        {
            gymId = GymId, trainerId = Coach, memberId = Member, sessionCount, totalPrice, paymentMethod, notPaidYet,
        })).GetGuid();

    private async Task<Guid> PayForAsync(Guid package, decimal amount) =>
        (await Desk.CreateAsync("api/v1/billing/payments", new
        {
            gymId = GymId, memberId = Member, amount, paymentMethod = "Cash", purpose = "SessionPackage", referenceId = package,
        })).GetGuid();

    private async Task<(string? State, decimal Paid)> MoneyAsync() => MoneyOf((await PackagesAsync()).Single());

    private static (string? State, decimal Paid) MoneyOf(JsonElement package) =>
        (package.GetProperty("moneyState").GetString(), package.GetProperty("paidAmount").GetDecimal());

    [Fact]
    public async Task A_package_shows_what_was_paid_of_its_price_until_it_is_all_paid()
    {
        var package = await SellAsync(notPaidYet: true);
        (await MoneyAsync()).Should().Be(("NotPaid", 0m));

        await PayForAsync(package, 1000m);
        (await MoneyAsync()).Should().Be(("PartPaid", 1000m));

        await PayForAsync(package, 2000m);
        (await MoneyAsync()).Should().Be(("Paid", 3000m));
    }

    // Phones not updated yet, and every sale before today, say nothing about the money.
    [Theory]
    [InlineData(3000, null, "NotRecorded", 0)]
    [InlineData(3000, "Cash", "Paid", 3000)]
    [InlineData(null, null, "Free", 0)]
    public async Task Only_what_is_known_is_said_about_the_money(int? price, string? method, string state, int paid)
    {
        await SellAsync(price, method);

        (await MoneyAsync()).Should().Be((state, paid));
        (await Desk.ReadAsync(WhoOwes)).GetArrayLength().Should().Be(0);
    }

    [Fact]
    public async Task A_payment_the_owner_cancelled_is_owed_again()
    {
        await SellAsync(paymentMethod: "Cash");
        var payment = (await Desk.ReadAsync($"api/v1/billing/members/{Member}/payments"))[0].GetProperty("id").GetGuid();

        await Owner.PostAsync($"api/v1/billing/payments/{payment}/void", new { reason = "Typed twice" })
            .DataAsync();

        (await MoneyAsync()).Should().Be(("NotPaid", 0m));
    }

    // She trained all her sessions and never paid: she is exactly who the owner looks for.
    [Fact]
    public async Task Who_still_owes_is_listed_also_after_the_last_session()
    {
        var owed = await SellAsync(notPaidYet: true, sessionCount: 1);
        await SellAsync(totalPrice: 500m, paymentMethod: "Cash");
        await UseAsync(owed);

        var debts = await Desk.ReadAsync(WhoOwes);

        debts.Column<Guid>("id").Should().Equal(owed);
        debts[0].GetProperty("status").GetString().Should().Be("Exhausted");
    }

    [Fact]
    public async Task A_coach_is_not_told_what_the_client_paid()
    {
        await SellAsync(paymentMethod: "Cash");
        var coach = InTheGym(CreateTrainerClient(Coach, GymId));

        foreach (var url in new[] { "api/v1/billing/packages", WhoOwes, "api/v1/billing/packages/my-clients" })
        {
            var package = (await coach.ReadAsync(url)).EnumerateArray().Single();
            package.GetProperty("moneyState").ValueKind.Should().Be(JsonValueKind.Null, url);
            package.GetProperty("paidAmount").ValueKind.Should().Be(JsonValueKind.Null, url);
        }
    }

    private Task UseAsync(Guid package) => EditPackageAsync(package, p => p.UseSession(Guid.NewGuid()));
}
