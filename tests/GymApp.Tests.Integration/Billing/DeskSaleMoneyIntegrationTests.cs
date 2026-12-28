using System.Net;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// Reception sells and takes money the way the staff app and website do it, and the owner's numbers
/// must agree with what was sold: every sale is money once, for the right person, with the right coach.
/// </summary>
public sealed class DeskSaleMoneyIntegrationTests : DeskSalesTest
{
    public DeskSaleMoneyIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    [Fact]
    public async Task A_package_sold_from_the_list_and_paid_is_in_the_income_and_the_members_payments()
    {
        var package = (await Desk.CreateAsync("api/v1/billing/packages/assign", TemplateSale(await TwelveSessionsFor2000Async(), "Card"))).GetGuid();

        (await IncomeAsync()).Should().Be(2000m);
        var payment = (await Desk.ReadAsync($"api/v1/billing/members/{Member}/payments")).EnumerateArray().Single();
        payment.GetProperty("paymentMethod").GetString().Should().Be("Card");
        payment.GetProperty("referenceId").GetGuid().Should().Be(package);
        (await Owner.ReadAsync("api/v1/billing/revenue/by-trainer")).Column<decimal>("totalRevenue").Should().Equal(2000m);
    }

    // Phones that have not been updated send no payment method: the desk records that money itself.
    [Fact]
    public async Task A_package_sold_without_saying_how_it_was_paid_adds_no_income_until_the_desk_records_it()
    {
        var package = (await Desk.CreateAsync("api/v1/billing/packages/assign", TemplateSale(await TwelveSessionsFor2000Async()))).GetGuid();
        (await IncomeAsync()).Should().Be(0m);

        await PayAsync(new { gymId = GymId, memberId = Member, amount = 2000m, paymentMethod = "Cash", purpose = "SessionPackage", referenceId = package })
            .ShouldBeAsync(HttpStatusCode.Created);

        (await IncomeAsync()).Should().Be(2000m);
        (await PackagesAsync()).Should().ContainSingle("paying for a package is not buying a second one");
    }

    [Fact]
    public async Task Money_for_a_package_of_somebody_else_is_refused()
    {
        var payment = new { gymId = GymId, memberId = Member, amount = 2000m, paymentMethod = "Cash", purpose = "SessionPackage", referenceId = Guid.NewGuid() };

        (await PayAsync(payment).ErrorCodeAsync()).Should().Be("Billing.PackageNotFound");
        (await IncomeAsync()).Should().Be(0m);
    }

    [Fact]
    public async Task Record_payment_for_sessions_sent_twice_is_one_sale_and_one_payment()
    {
        var first = (await Desk.CreateAsync("api/v1/billing/payments", SessionsPayment(Coach))).GetGuid();
        var again = (await Desk.CreateAsync("api/v1/billing/payments", SessionsPayment(Coach))).GetGuid();

        again.Should().Be(first);
        (await IncomeAsync()).Should().Be(1200m);
        (await PackagesAsync()).Should().ContainSingle();
    }

    [Fact]
    public async Task Record_payment_does_not_give_a_second_coach_while_sessions_are_left()
    {
        await Desk.CreateAsync("api/v1/billing/payments", SessionsPayment(Coach));

        (await PayAsync(SessionsPayment(coach: Guid.NewGuid())).ErrorCodeAsync()).Should().Be("Billing.Coach.AlreadyExists");

        (await IncomeAsync()).Should().Be(1200m);
        (await PackagesAsync()).Should().ContainSingle();
    }

    // The app gives a payment its number before sending it, so sending it again changes nothing.
    [Fact]
    public async Task A_payment_sent_again_after_a_lost_answer_is_the_same_payment()
    {
        var payment = new { paymentId = Guid.NewGuid(), gymId = GymId, memberId = Member, amount = 300m, paymentMethod = "Cash", purpose = "Membership" };

        var first = (await Desk.CreateAsync("api/v1/billing/payments", payment)).GetGuid();
        var again = (await Desk.CreateAsync("api/v1/billing/payments", payment)).GetGuid();

        (first, again).Should().Be((payment.paymentId, payment.paymentId));
        (await IncomeAsync()).Should().Be(300m);
    }

    [Theory]
    [InlineData("api/v1/billing/packages/quick-assign")]
    [InlineData("api/v1/billing/payments")]
    public async Task Nothing_is_sold_to_a_person_who_is_not_in_the_gym(string saleUrl)
    {
        var sale = new
        {
            gymId = GymId, memberId = Guid.NewGuid(), trainerId = Coach, sessionCount = 8,
            totalPrice = 800m, amount = 800m, paymentMethod = "Cash", purpose = "Membership",
        };

        (await Desk.PostAsync(saleUrl, sale).ErrorCodeAsync()).Should().Be("Gyms.MemberNotOnRoster");

        (await IncomeAsync()).Should().Be(0m);
    }

    // The coach left the gym with ten of her sessions unused: no other coach could ever be given to her.
    [Fact]
    public async Task A_member_whose_coach_left_the_gym_can_be_given_another_coach()
    {
        await Desk.CreateAsync("api/v1/billing/payments", SessionsPayment(Coach));
        await CoachLeavesAsync();

        await Desk.PostAsync("api/v1/billing/packages/quick-assign", new { gymId = GymId, memberId = Member, trainerId = Guid.NewGuid(), sessionCount = 8 })
            .ShouldBeAsync(HttpStatusCode.Created);
    }

    [Fact]
    public async Task Nothing_is_sold_with_a_coach_who_left_the_gym()
    {
        await CoachLeavesAsync();

        (await PayAsync(SessionsPayment(Coach)).ErrorCodeAsync()).Should().Be("Billing.CoachNotInGym");
        (await IncomeAsync()).Should().Be(0m);
    }

    [Fact]
    public async Task The_payments_page_says_how_many_payments_there_are_not_how_many_it_shows()
    {
        foreach (var amount in new[] { 10m, 20m, 30m })
            await Desk.CreateAsync("api/v1/billing/payments", new { gymId = GymId, memberId = Member, amount, paymentMethod = "Cash", purpose = "Product" });

        var page = await Desk.ReadAsync("api/v1/billing/payments?page=1&pageSize=2");

        page.GetProperty("items").GetArrayLength().Should().Be(2);
        page.GetProperty("totalCount").GetInt32().Should().Be(3);
        page.GetProperty("totalPages").GetInt32().Should().Be(2);
        await Desk.GetAsync("api/v1/billing/payments?page=0&pageSize=0").ShouldBeAsync(HttpStatusCode.OK);
    }

    // PRODUCT_SPEC 1.4: income and coach pay are for the owner and the manager.
    [Fact]
    public async Task Reception_does_not_see_the_gyms_income_or_what_a_coach_earns()
    {
        string[] pages = ["api/v1/billing/revenue", "api/v1/billing/revenue/by-trainer", $"api/v1/billing/trainers/{Coach}/earnings"];
        var manager = InTheGym(Staff("Manager"));

        foreach (var page in pages)
        {
            await Desk.GetAsync(page).ShouldBeAsync(HttpStatusCode.Forbidden);
            await manager.GetAsync(page).ShouldBeAsync(HttpStatusCode.OK);
            await Owner.GetAsync(page).ShouldBeAsync(HttpStatusCode.OK);
        }
    }

    [Fact]
    public async Task A_member_who_was_removed_is_off_the_list_of_running_packages()
    {
        await Desk.CreateAsync("api/v1/billing/payments", SessionsPayment(Coach));
        var running = "api/v1/billing/packages?status=Active";
        (await Desk.ReadAsync(running)).Column<Guid>("memberId").Should().Equal(Member);

        await Owner.DeleteAsync($"api/v1/gyms/{GymId}/members/{Member}").ShouldBeAsync(HttpStatusCode.NoContent);

        (await Desk.ReadAsync(running)).GetArrayLength().Should().Be(0);
        (await PackagesAsync()).Should().ContainSingle("what they bought is still on record");
    }
}
