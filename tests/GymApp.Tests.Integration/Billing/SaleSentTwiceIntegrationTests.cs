using System.Net;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// A bad line sends one press of "Sell" several times, some of them at the same moment. The gym sold
/// once and was paid once, and every copy is answered as if it were the only one.
/// </summary>
public sealed class SaleSentTwiceIntegrationTests : DeskSalesTest
{
    private const string FromTheList = "api/v1/billing/packages/assign";
    private const string AnySize = "api/v1/billing/packages/quick-assign";

    public SaleSentTwiceIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private async Task<object> SaleAsync(string url, string? paymentMethod) => url == FromTheList
        ? TemplateSale(await TwelveSessionsFor2000Async(), paymentMethod)
        : new { gymId = GymId, trainerId = Coach, memberId = Member, sessionCount = 12, totalPrice = 2000m, paymentMethod };

    private async Task<List<Guid>> SendAtOnceAsync(string url, object body)
    {
        var answers = await Task.WhenAll(Enumerable.Range(0, 5).Select(_ => Desk.PostAsync(url, body)));
        return (await Task.WhenAll(answers.Select(a => a.DataAsync(HttpStatusCode.Created)))).Select(id => id.GetGuid()).ToList();
    }

    private async Task MemberPaidOnceAsync(decimal amount)
    {
        (await IncomeAsync()).Should().Be(amount);
        (await Desk.ReadAsync($"api/v1/billing/members/{Member}/payments")).GetArrayLength().Should().Be(1);
    }

    [Theory]
    [InlineData(FromTheList)]
    [InlineData(AnySize)]
    public async Task The_same_sale_sent_several_times_at_once_is_one_package_and_one_payment(string url)
    {
        var sold = await SendAtOnceAsync(url, await SaleAsync(url, "Cash"));

        sold.Distinct().Should().ContainSingle("every copy is answered with the package that was sold");
        (await PackagesAsync()).Should().ContainSingle();
        await MemberPaidOnceAsync(2000m);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task Record_payment_for_sessions_sent_several_times_at_once_is_one_sale(bool numbered)
    {
        Guid? number = numbered ? Guid.NewGuid() : null;
        var sale = new
        {
            paymentId = number, gymId = GymId, memberId = Member, amount = 1200m, paymentMethod = "Cash",
            purpose = "SessionPackage", trainerId = Coach, sessionCount = 8,
        };

        var paid = await SendAtOnceAsync("api/v1/billing/payments", sale);

        paid.Distinct().Should().ContainSingle();
        if (numbered)
            paid[0].Should().Be(number!.Value, "the payment keeps the number the app gave it");
        (await PackagesAsync()).Should().ContainSingle();
        await MemberPaidOnceAsync(1200m);
    }

    [Fact]
    public async Task The_same_numbered_payment_sent_several_times_at_once_is_one_payment()
    {
        var payment = new { paymentId = Guid.NewGuid(), gymId = GymId, memberId = Member, amount = 300m, paymentMethod = "Cash", purpose = "Membership" };

        var paid = await SendAtOnceAsync("api/v1/billing/payments", payment);

        paid.Should().OnlyContain(id => id == payment.paymentId);
        await MemberPaidOnceAsync(300m);
    }

    [Fact]
    public async Task A_number_that_belongs_to_another_members_payment_is_refused_and_not_a_crash()
    {
        var other = Guid.NewGuid();
        await PtTestGym.AddMemberAsync(Factory.Services, GymId, other);
        var number = Guid.NewGuid();
        object PaymentOf(Guid member) => new { paymentId = number, gymId = GymId, memberId = member, amount = 300m, paymentMethod = "Cash", purpose = "Membership" };
        await Desk.CreateAsync("api/v1/billing/payments", PaymentOf(other));

        await PayAsync(PaymentOf(Member)).ShouldBeAsync(HttpStatusCode.Conflict);

        (await IncomeAsync()).Should().Be(300m);
    }

    // Reception pressed "not paid yet", the member then pulled out the cash, and she sold it again
    // with "cash": the answer was good and the money was nowhere.
    [Theory]
    [InlineData(FromTheList)]
    [InlineData(AnySize)]
    public async Task A_sale_repeated_with_the_money_records_the_money_on_the_package_already_sold(string url)
    {
        var unpaid = await SaleAsync(url, paymentMethod: null);
        var first = (await Desk.CreateAsync(url, unpaid)).GetGuid();
        (await IncomeAsync()).Should().Be(0m);

        var paid = url == FromTheList
            ? TemplateSale((await PackagesAsync())[0].GetProperty("templateId").GetGuid(), "Cash")
            : await SaleAsync(url, "Cash");
        var again = await SendAtOnceAsync(url, paid);

        again.Should().OnlyContain(id => id == first);
        (await PackagesAsync()).Should().ContainSingle();
        await MemberPaidOnceAsync(2000m);
    }
}
