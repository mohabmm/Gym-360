using System.Net;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// D-21, the owner's words: «إلغاء الباقي بس». Reception sold the wrong package: it cancels what is left,
/// the sessions taken stay counted, and the money given back is written down. If only the price was
/// wrong, the price is put right and the package goes on.
/// </summary>
public sealed class CancelPackageTests : DeskSalesTest
{
    private const string Packages = "api/v1/billing/packages";

    public CancelPackageTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    /// <summary>Ten sessions for 2,000 with three taken; paid in cash unless said otherwise.</summary>
    private sealed record Sale
    {
        public int Taken { get; init; } = 3;
        public decimal? Paid { get; init; } = 2000m;
        public decimal? Price { get; init; } = 2000m;
    }

    /// <summary>What reception fills in to cancel it.</summary>
    private sealed record CancelForm
    {
        public string Reason => "اتباعت غلط";
        public string PaymentMethod => "Cash";
        public decimal GivenBack { get; init; } = 1400m;
        public int SessionsLeft { get; init; } = 7;
        public Guid PaymentId { get; init; } = Guid.NewGuid();
    }

    private async Task<Guid> SellAsync(Sale? asked = null)
    {
        var sale = asked ?? new Sale();
        var package = (await Desk.CreateAsync($"{Packages}/quick-assign", new
        {
            gymId = GymId, trainerId = Coach, memberId = Member, sessionCount = 10, totalPrice = sale.Price,
            paymentMethod = sale.Paid is null ? null : "Cash", paidAmount = sale.Paid, notPaidYet = sale.Paid is null,
        })).GetGuid();
        for (var i = 0; i < sale.Taken; i++)
            await EditPackageAsync(package, p => p.UseSession(Guid.NewGuid()));
        return package;
    }

    private Task<HttpResponseMessage> CancelAsync(Guid package, object cancel) => Desk.PostAsync($"{Packages}/{package}/cancel", cancel);

    private async Task<JsonElement> PackageAsync() => (await PackagesAsync()).Single();

    private async Task<(string? State, decimal Paid, decimal Due)> MoneyAsync()
    {
        var package = await PackageAsync();
        return (package.GetProperty("moneyState").GetString(), package.GetProperty("paidAmount").GetDecimal(), package.GetProperty("amountDue").GetDecimal());
    }

    [Fact]
    public async Task What_is_left_is_cancelled_the_sessions_taken_stay_and_the_money_given_back_leaves_the_income()
    {
        var package = await SellAsync();
        (await IncomeAsync()).Should().Be(2000m);

        await CancelAsync(package, new CancelForm()).DataAsync();

        var now = await PackageAsync();
        now.GetProperty("status").GetString().Should().Be("Cancelled");
        now.GetProperty("cancelledSessions").GetInt32().Should().Be(7);
        now.GetProperty("remainingSessions").GetInt32().Should().Be(0);
        now.GetProperty("givenBackAmount").GetDecimal().Should().Be(1400m);
        now.GetProperty("cancelReason").GetString().Should().Be("اتباعت غلط");
        now.GetProperty("cancelledAt").ValueKind.Should().Be(JsonValueKind.String);
        (await MoneyAsync()).Should().Be(("Paid", 600m, 600m));
        (await IncomeAsync()).Should().Be(600m);
    }

    [Theory]
    [InlineData(500, "PartPaid")]
    [InlineData(600, "Paid")]
    public async Task Who_paid_a_part_owes_only_the_sessions_taken(decimal paid, string state)
    {
        var package = await SellAsync(new() { Paid = paid });

        await CancelAsync(package, new CancelForm { GivenBack = 0m }).DataAsync();

        (await MoneyAsync()).Should().Be((state, paid, 600m));
        var owing = (await Desk.ReadAsync($"{Packages}?owes=true")).GetArrayLength();
        owing.Should().Be(state == "PartPaid" ? 1 : 0);
    }

    [Fact]
    public async Task Nothing_taken_and_nothing_paid_leaves_no_debt()
    {
        var package = await SellAsync(new() { Taken = 0, Paid = null });

        await CancelAsync(package, new CancelForm { GivenBack = 0m, SessionsLeft = 10 }).DataAsync();

        (await MoneyAsync()).Should().Be(("Paid", 0m, 0m));
        (await Desk.ReadAsync($"{Packages}?owes=true")).GetArrayLength().Should().Be(0);
    }

    [Theory]
    [InlineData(2000.01)]
    [InlineData(-1)]
    public async Task More_than_was_paid_is_never_given_back(decimal givenBack)
    {
        var package = await SellAsync();

        (await CancelAsync(package, new CancelForm { GivenBack = givenBack })).StatusCode.Should().Be(HttpStatusCode.BadRequest);

        (await PackageAsync()).GetProperty("status").GetString().Should().Be("Active");
        (await IncomeAsync()).Should().Be(2000m);
    }

    [Fact]
    public async Task Without_a_reason_nothing_is_cancelled()
    {
        var package = await SellAsync();

        var refused = await CancelAsync(package, new { reason = " ", givenBack = 0m, sessionsLeft = 7 });

        refused.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await PackageAsync()).GetProperty("status").GetString().Should().Be("Active");
    }

    // Pressed twice, or sent again because the answer was lost on the way.
    [Fact]
    public async Task Pressed_four_times_it_is_one_cancel_and_the_money_leaves_once()
    {
        var package = await SellAsync();
        var cancel = new CancelForm();

        var answers = await Task.WhenAll(Enumerable.Range(0, 4).Select(_ => CancelAsync(package, cancel)));

        answers.Should().OnlyContain(a => a.IsSuccessStatusCode);
        (await IncomeAsync()).Should().Be(600m);
    }

    // The second press read the package just before the first one was saved, and its money just after.
    [Fact]
    public async Task A_press_that_finds_its_own_money_already_given_back_is_told_it_is_done()
    {
        var package = await SellAsync();
        var cancel = new CancelForm();
        await CancelAsync(package, cancel).DataAsync();
        await GetService<BillingDbContext>().SessionPackages.Where(p => p.Id == package)
            .ExecuteUpdateAsync(p => p.SetProperty(x => x.Status, PackageStatus.Active).SetProperty(x => x.RemainingSessions, 7));

        (await CancelAsync(package, cancel)).IsSuccessStatusCode.Should().BeTrue();
        (await IncomeAsync()).Should().Be(600m);
    }

    [Fact]
    public async Task The_same_cancel_with_no_money_given_back_sent_again_is_done_and_a_colleagues_is_told_so()
    {
        var package = await SellAsync();
        await CancelAsync(package, new CancelForm { GivenBack = 0m }).DataAsync();

        (await CancelAsync(package, new CancelForm { GivenBack = 0m })).IsSuccessStatusCode.Should().BeTrue();
        var colleague = await InTheGym(Staff("Manager")).PostAsync($"{Packages}/{package}/cancel", new CancelForm { GivenBack = 500m });

        colleague.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await colleague.ErrorCodeAsync()).Should().Be("Billing.PackageCancelled.Conflict");
        (await IncomeAsync()).Should().Be(2000m);
    }

    // The page said "7 will be cancelled" and the coach recorded one more meanwhile.
    [Fact]
    public async Task When_a_session_was_recorded_since_the_question_the_desk_looks_again()
    {
        var package = await SellAsync();
        await EditPackageAsync(package, p => p.UseSession(Guid.NewGuid()));

        var refused = await CancelAsync(package, new CancelForm());

        (await refused.ErrorCodeAsync()).Should().Be("Billing.PackageSessions.Conflict");
        (await PackageAsync()).GetProperty("status").GetString().Should().Be("Active");
    }

    [Fact]
    public async Task A_package_that_is_used_up_has_nothing_to_cancel()
    {
        var package = await SellAsync(new() { Taken = 10 });

        (await CancelAsync(package, new CancelForm { GivenBack = 0m, SessionsLeft = 0 }).ErrorCodeAsync()).Should().Be("Billing.NothingLeftToCancel");
    }

    [Fact]
    public async Task Free_sessions_are_cancelled_with_no_money_at_all()
    {
        var package = await SellAsync(new() { Taken = 1, Paid = null, Price = null });

        await CancelAsync(package, new CancelForm { GivenBack = 0m, SessionsLeft = 9 }).DataAsync();

        (await MoneyAsync()).Should().Be(("Free", 0m, 0m));
    }

    // The point of it all: the right package, with another coach, a minute later.
    [Fact]
    public async Task Another_package_with_another_coach_is_sold_right_after()
    {
        await CancelAsync(await SellAsync(), new CancelForm()).DataAsync();

        await Desk.CreateAsync($"{Packages}/quick-assign", new
        {
            gymId = GymId, trainerId = Guid.NewGuid(), memberId = Member, sessionCount = 4, totalPrice = 900m, paymentMethod = "Cash",
        });

        (await PackagesAsync()).Select(p => p.GetProperty("status").GetString()).Should().BeEquivalentTo("Active", "Cancelled");
    }

    [Fact]
    public async Task Who_cancelled_is_not_someone_who_finished_and_did_not_renew()
    {
        await CancelAsync(await SellAsync(), new CancelForm()).DataAsync();

        (await Desk.ReadAsync($"{Packages}/finished")).GetArrayLength().Should().Be(0);
    }

    // They finished one, "renewed" by mistake, and the renewal was cancelled untouched: they still did not renew.
    [Fact]
    public async Task A_renewal_cancelled_untouched_leaves_them_on_the_list_to_call()
    {
        await SellAsync(new() { Taken = 10 });
        var mistake = await SellAsync(new() { Taken = 0 });

        await CancelAsync(mistake, new CancelForm { GivenBack = 2000m, SessionsLeft = 10 }).DataAsync();

        (await Desk.ReadAsync($"{Packages}/finished")).Column<Guid>("memberId").Should().Equal(Member);
    }

    [Theory]
    [InlineData(0, 0)]
    [InlineData(3, 1)]
    public async Task A_sale_cancelled_untouched_is_not_counted_as_a_sale(int taken, int sold)
    {
        await CancelAsync(await SellAsync(new() { Taken = taken }), new CancelForm { SessionsLeft = 10 - taken }).DataAsync();

        var totals = (await Owner.ReadAsync("api/v1/billing/pt-dashboard")).GetProperty("totals");

        totals.GetProperty("newPaidPackages").GetInt32().Should().Be(sold);
        totals.GetProperty("sessionsLogged").GetInt32().Should().Be(taken);
    }

    [Fact]
    public async Task Money_given_back_wrongly_is_put_right_and_more_can_be_given_later()
    {
        var package = await SellAsync();
        var back = Guid.NewGuid();
        await CancelAsync(package, new CancelForm { GivenBack = 140m, PaymentId = back }).DataAsync();

        await Desk.PostAsync($"{Packages}/{package}/payments/{back}/correct",
            new { reason = "كتبنا 140 بدل 1300", amount = 1300m, paymentMethod = "Cash", paymentId = Guid.NewGuid() }).DataAsync();
        (await MoneyAsync()).Paid.Should().Be(700m);

        await Desk.CreateAsync($"{Packages}/{package}/refunds", new { paymentId = Guid.NewGuid(), amount = 100m, paymentMethod = "Cash" });

        (await MoneyAsync()).Should().Be(("Paid", 600m, 600m));
        var history = (await Desk.ReadAsync($"{Packages}/{package}/payments")).EnumerateArray().ToList();
        history.Where(p => p.GetProperty("isGivenBack").GetBoolean()).Sum(p => p.GetProperty("amount").GetDecimal()).Should().Be(-1540m);
    }

    [Fact]
    public async Task Money_is_given_back_only_for_a_cancelled_package()
    {
        var package = await SellAsync();

        var refused = await Desk.PostAsync($"{Packages}/{package}/refunds", new { paymentId = Guid.NewGuid(), amount = 100m, paymentMethod = "Cash" });

        (await refused.ErrorCodeAsync()).Should().Be("Billing.PackageNotCancelled");
    }

    [Fact]
    public async Task Only_the_price_was_wrong_so_the_package_goes_on_with_the_right_one()
    {
        var package = await SellAsync(new() { Paid = 500m });

        await Desk.PostAsync($"{Packages}/{package}/price", new { totalPrice = 1500m, reason = "السعر اتكتب غلط" }).DataAsync();

        (await MoneyAsync()).Should().Be(("PartPaid", 500m, 1500m));
        var now = await PackageAsync();
        now.GetProperty("priceBefore").GetDecimal().Should().Be(2000m);
        now.GetProperty("remainingSessions").GetInt32().Should().Be(7);
    }

    // The next month they buy what they bought at first: "already saved", for ever.
    [Fact]
    public async Task The_same_offer_is_sold_again_after_the_price_of_the_first_one_was_put_right()
    {
        var first = await SellAsync();
        var payment = (await Desk.ReadAsync($"{Packages}/{first}/payments"))[0].GetProperty("id").GetGuid();
        await Desk.PostAsync($"{Packages}/{first}/payments/{payment}/correct", new { reason = "لسه ما دفعش" }).DataAsync();
        await Desk.PostAsync($"{Packages}/{first}/price", new { totalPrice = 1500m, reason = "عرض" }).DataAsync();
        await CancelAsync(first, new CancelForm { GivenBack = 0m }).DataAsync();

        (await SellAsync(new() { Taken = 0 })).Should().NotBe(first);
    }

    [Theory]
    [InlineData(400, "Billing.PriceBelowPaid")]
    [InlineData(0, "VALIDATION_ERROR")]
    public async Task A_price_that_cannot_be_right_is_refused(decimal price, string code)
    {
        var package = await SellAsync(new() { Paid = 500m });

        var refused = await Desk.PostAsync($"{Packages}/{package}/price", new { totalPrice = price, reason = "غلط" });

        refused.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await refused.Content.ReadAsStringAsync()).Should().Contain(code == "VALIDATION_ERROR" ? "otalPrice" : code);
        (await PackageAsync()).GetProperty("totalPrice").GetDecimal().Should().Be(2000m);
    }

    [Fact]
    public async Task Reception_does_it_in_every_gym_until_the_gym_leaves_it_to_the_manager()
    {
        var package = await SellAsync();
        await SwitchAsync(FeatureKeys.PtDeskCorrections, on: false);

        (await CancelAsync(package, new CancelForm())).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        await InTheGym(Staff("Manager")).PostAsync($"{Packages}/{package}/cancel", new CancelForm()).DataAsync();

        (await PackageAsync()).GetProperty("status").GetString().Should().Be("Cancelled");
    }

    [Fact]
    public async Task A_coach_cancels_nothing_and_another_gym_does_not_find_it()
    {
        var package = await SellAsync();

        var coach = await InTheGym(CreateTrainerClient(Coach, GymId)).PostAsync($"{Packages}/{package}/cancel", new CancelForm());
        var elsewhere = await CreateStaffClient(Guid.NewGuid(), Guid.NewGuid()).PostAsync($"{Packages}/{package}/cancel", new CancelForm());

        coach.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        elsewhere.IsSuccessStatusCode.Should().BeFalse();
        (await PackageAsync()).GetProperty("status").GetString().Should().Be("Active");
    }
}
