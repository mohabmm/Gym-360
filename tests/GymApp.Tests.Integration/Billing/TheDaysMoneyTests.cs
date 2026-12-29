using System.Net;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Time;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// X-3: in the evening the till is counted against «النهارده». The gym has the income pages switched off,
/// as every gym today, and still sees what came in for packages and what was handed back.
/// </summary>
public sealed class TheDaysMoneyTests : DeskSalesTest
{
    private const string Packages = "api/v1/billing/packages";
    private const string SellAny = $"{Packages}/quick-assign";

    public TheDaysMoneyTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    protected override string Preset => FeatureRegistry.PtModulePreset;

    private static DateTime Midnight => GymCalendar.StartOfDayUtc(GymCalendar.LocalDate(DateTime.UtcNow));

    private async Task<Guid> SellAsync(decimal paid) => (await Desk.CreateAsync(SellAny, new
    {
        gymId = GymId, trainerId = Coach, memberId = Member, sessionCount = 10, totalPrice = 2000m, paymentMethod = "Cash", paidAmount = paid,
    })).GetGuid();

    private async Task<JsonElement> TotalsAsync(DateTime from) =>
        (await Owner.ReadAsync($"api/v1/billing/pt-dashboard?from={from:O}&to={DateTime.UtcNow.AddMinutes(1):O}")).GetProperty("totals");

    private async Task ShouldBeAsync(DateTime from, (decimal Received, decimal GivenBack) money)
    {
        var totals = await TotalsAsync(from);
        (totals.GetProperty("moneyReceived").GetDecimal(), totals.GetProperty("moneyGivenBack").GetDecimal()).Should().Be(money);
    }

    private async Task CancelAsync(Guid package, decimal? givenBack = null) => await Desk.PostAsync($"{Packages}/{package}/cancel",
        new { reason = "اتباعت غلط", givenBack, paymentMethod = "Cash", paymentId = Guid.NewGuid() }).ShouldBeAsync(HttpStatusCode.OK);

    private async Task TheRightOneSoldNowCountsAsRenewalsAsync(int renewals)
    {
        await SellAsync(paid: 1500m);
        (await TotalsAsync(Midnight)).GetProperty("renewals").GetInt32().Should().Be(renewals);
    }

    /// <summary>All that was written until now changed hands at this moment.</summary>
    private async Task PaidAtAsync(DateTime when)
    {
        using var scope = Factory.Services.CreateScope();
        await scope.ServiceProvider.GetRequiredService<BillingDbContext>().Payments.Where(p => p.GymId == GymId)
            .ExecuteUpdateAsync(p => p.SetProperty(x => x.PaidAt, when));
    }

    [Fact]
    public async Task Today_says_what_came_in_for_packages_and_what_was_handed_back()
    {
        await ShouldBeAsync(Midnight, (0m, 0m));
        var package = await SellAsync(paid: 500m);
        await Desk.CreateAsync($"{Packages}/{package}/payments", new { paymentId = Guid.NewGuid(), amount = 700m, paymentMethod = "Card" });
        await CancelAsync(package, givenBack: 900m);

        await ShouldBeAsync(Midnight, (1200m, 900m));
    }

    // 00:30 in Cairo is still yesterday in UTC, and 23:30 yesterday is not today.
    [Fact]
    public async Task The_day_is_the_gyms_own_day_also_for_a_phone_set_to_another_time_zone()
    {
        await SellAsync(paid: 500m);

        await PaidAtAsync(Midnight.AddMinutes(1));
        await ShouldBeAsync(Midnight, (500m, 0m));
        await ShouldBeAsync(Midnight.AddHours(2), (500m, 0m));

        await PaidAtAsync(Midnight.AddMinutes(-30));
        await ShouldBeAsync(Midnight, (0m, 0m));
        await ShouldBeAsync(Midnight.AddDays(-1), (500m, 0m));
    }

    // Yesterday's mistake put right today: today's till did not get 700.
    [Fact]
    public async Task A_payment_put_right_later_stays_on_the_day_it_was_paid()
    {
        var package = await SellAsync(paid: 1000m);
        await PaidAtAsync(Midnight.AddHours(-5));
        var wrong = (await Desk.ReadAsync($"{Packages}/{package}/payments"))[0].GetProperty("id").GetGuid();

        await Desk.CreateAsync($"{Packages}/{package}/payments/{wrong}/correct",
            new { reason = "كتبنا 1000 بدل 700", amount = 700m, paymentMethod = "Cash", paymentId = Guid.NewGuid() });

        await ShouldBeAsync(Midnight, (0m, 0m));
        await ShouldBeAsync(Midnight.AddDays(-1), (700m, 0m));
    }

    // A-5: the wrong package was cancelled after a session, and the right one sold to the same new client.
    [Fact]
    public async Task The_right_package_after_a_cancelled_wrong_one_is_not_a_renewal()
    {
        var wrong = await SellAsync(paid: 2000m);
        await EditPackageAsync(wrong, p => p.UseSession(Guid.NewGuid()));
        await CancelAsync(wrong);

        await TheRightOneSoldNowCountsAsRenewalsAsync(0);
    }

    [Fact]
    public async Task Who_finished_one_before_the_wrong_one_did_renew()
    {
        var first = await SellAsync(paid: 2000m);
        for (var i = 0; i < 10; i++)
            await EditPackageAsync(first, p => p.UseSession(Guid.NewGuid()));
        var wrong = await SellAsync(paid: 100m);
        await CancelAsync(wrong);

        await TheRightOneSoldNowCountsAsRenewalsAsync(1);
    }
}
