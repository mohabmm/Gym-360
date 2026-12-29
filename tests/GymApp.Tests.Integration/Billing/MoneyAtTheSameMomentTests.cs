using System.Net;
using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// Two people at the desk write money for one package within a blink: every rule was checked before
/// either was saved, so both were, and a package of 2,600 had 4,200 paid. Whoever comes second is
/// checked again against what the first one wrote.
/// </summary>
public sealed class MoneyAtTheSameMomentTests : DeskSalesTest
{
    private const string Packages = "api/v1/billing/packages";

    public MoneyAtTheSameMomentTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    /// <summary>One press at the desk: where it goes and what it says.</summary>
    private sealed record Press(string Url, object Says);

    private sealed record Sold(Guid Id)
    {
        public string Url => $"{Packages}/{Id}";

        public Press Pay(decimal amount) => new($"{Url}/payments", new { paymentId = Guid.NewGuid(), amount, paymentMethod = "Cash" });

        public Press GiveBack(decimal amount) => new($"{Url}/refunds", new { paymentId = Guid.NewGuid(), amount, paymentMethod = "Cash" });

        public Press Cancel(decimal givenBack) => new($"{Url}/cancel",
            new { reason = "اتباعت غلط", givenBack, paymentMethod = "Cash", paymentId = Guid.NewGuid() });

        public Press NewPrice(decimal totalPrice) => new($"{Url}/price", new { totalPrice, reason = "السعر اتكتب غلط" });
    }

    /// <summary>Ten sessions for 2,000 with this much paid.</summary>
    private async Task<Sold> SellAsync(decimal paid) => new((await Desk.CreateAsync($"{Packages}/quick-assign", new
    {
        gymId = GymId, trainerId = Coach, memberId = Member, sessionCount = 10, totalPrice = 2000m, paymentMethod = "Cash", paidAmount = paid,
    })).GetGuid());

    private async Task<List<HttpStatusCode>> TogetherAsync(params Press[] presses) =>
        (await Task.WhenAll(presses.Select((press, i) => (i % 2 == 0 ? Desk : Owner).PostAsync(press.Url, press.Says))))
        .Select(answer => answer.StatusCode).ToList();

    private async Task<decimal> OfAsync(Sold package, string amount) =>
        (await PackagesAsync()).Single(p => p.GetProperty("id").GetGuid() == package.Id).GetProperty(amount).GetDecimal();

    [Fact]
    public async Task Different_people_taking_money_at_once_never_take_more_than_is_left()
    {
        var package = await SellAsync(paid: 900m);

        var answers = await TogetherAsync([.. Enumerable.Range(0, 6).Select(_ => package.Pay(700m))]);

        answers.Count(a => a == HttpStatusCode.Created).Should().Be(1, "1,100 is left and each brings 700");
        answers.Where(a => a != HttpStatusCode.Created).Should().OnlyContain(a => a == HttpStatusCode.BadRequest);
        (await OfAsync(package, "paidAmount")).Should().Be(1600m);
    }

    [Fact]
    public async Task Different_parts_that_fit_are_all_taken()
    {
        var package = await SellAsync(paid: 1000m);

        (await TogetherAsync(package.Pay(300m), package.Pay(250m), package.Pay(200m), package.Pay(150m)))
            .Should().OnlyContain(a => a == HttpStatusCode.Created);

        (await OfAsync(package, "paidAmount")).Should().Be(1900m);
    }

    [Fact]
    public async Task Different_people_giving_money_back_at_once_never_give_more_than_was_paid()
    {
        var package = await SellAsync(paid: 1000m);
        await TogetherAsync(package.Cancel(givenBack: 0m));

        var answers = await TogetherAsync([.. Enumerable.Range(0, 5).Select(_ => package.GiveBack(600m))]);

        answers.Count(a => a == HttpStatusCode.Created).Should().Be(1);
        (await OfAsync(package, "paidAmount")).Should().Be(400m);
    }

    // Nothing was trained, so once it is cancelled nothing is left to pay: whichever comes first, the
    // package never ends cancelled with money taken after it.
    [Fact]
    public async Task Money_taken_while_a_colleague_cancels_is_checked_against_the_cancel()
    {
        for (var round = 0; round < 5; round++)
        {
            var package = await SellAsync(paid: 500m);

            var answers = await TogetherAsync(package.Pay(1500m), package.Cancel(givenBack: 500m));

            answers[1].Should().Be(HttpStatusCode.OK);
            (await OfAsync(package, "paidAmount")).Should().Be(answers[0] == HttpStatusCode.Created ? 1500m : 0m);
            answers[0].Should().BeOneOf(HttpStatusCode.Created, HttpStatusCode.BadRequest);
        }
    }

    [Fact]
    public async Task A_price_put_right_while_a_colleague_takes_money_never_ends_below_what_was_paid()
    {
        for (var round = 0; round < 5; round++)
        {
            var package = await SellAsync(paid: 500m);

            await TogetherAsync(package.Pay(1500m), package.NewPrice(1000m));

            (await OfAsync(package, "paidAmount")).Should().BeLessThanOrEqualTo(await OfAsync(package, "totalPrice"));
            await TogetherAsync(package.Cancel(givenBack: 0m));
        }
    }

    // The older page writes a payment for a package at its own address: it is the same money.
    [Fact]
    public async Task The_older_payment_address_is_checked_with_the_others()
    {
        var package = await SellAsync(paid: 900m);
        var older = new Press("api/v1/billing/payments", new
        {
            gymId = GymId, memberId = Member, amount = 700m, paymentMethod = "Cash", purpose = "SessionPackage", referenceId = package.Id,
        });

        var answers = await TogetherAsync(package.Pay(700m), older, package.Pay(700m), older);

        answers.Count(a => a == HttpStatusCode.Created).Should().Be(1);
        (await OfAsync(package, "paidAmount")).Should().Be(1600m);
    }
}
