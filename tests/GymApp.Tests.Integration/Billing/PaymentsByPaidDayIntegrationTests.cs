using System.Net.Http.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Communication.Infrastructure.Data;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// The desk's payments list goes by the day the member paid. Records brought in from the gym's old
/// sheet were all entered on one day, so by entry day the whole year landed on the day of the import.
/// </summary>
public sealed class PaymentsByPaidDayIntegrationTests : BaseIntegrationTest
{
    private static readonly DateTime LastMarch = new(2026, 3, 10, 12, 0, 0, DateTimeKind.Utc);

    public PaymentsByPaidDayIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    private static Payment Paid(Guid gymId, DateTime at) => Payment.Create(new PaymentDetails
    {
        GymId = gymId,
        MemberId = Guid.NewGuid(),
        Amount = Money.Create(500m),
        PaymentMethod = PaymentMethod.Cash,
        Purpose = PaymentPurpose.Membership,
        ReceiptNumber = $"RCP-{Guid.NewGuid():N}"[..20],
        RecordedBy = Guid.NewGuid(),
        PaidAt = at,
    });

    [Fact]
    public async Task The_list_shows_a_payment_in_the_month_it_was_paid_newest_first()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), FeatureRegistry.BusinessPreset);
        var billing = Scope.ServiceProvider.GetRequiredService<BillingDbContext>();
        billing.Payments.AddRange(Paid(gymId, LastMarch.AddDays(5)), Paid(gymId, DateTime.UtcNow), Paid(gymId, LastMarch));
        await billing.SaveChangesAsync();

        var march = await PtTestGym.DataAsync(
            CreateGymOwnerClient(gymId: gymId), $"api/v1/billing/payments?gymId={gymId}&from=2026-03-01&to=2026-03-31&page=1&pageSize=20");

        march.GetProperty("items").EnumerateArray().Select(p => p.GetProperty("paidAt").GetDateTime().Date)
            .Should().Equal(LastMarch.AddDays(5).Date, LastMarch.Date);
    }

    // The phone goes on the person's list at sign-in; signing out must take it off again.
    [Fact]
    public async Task A_phone_that_signed_out_is_off_the_persons_list()
    {
        const string url = "api/v1/notifications/device-tokens";
        var (member, phone) = (Guid.NewGuid(), $"phone-{Guid.NewGuid():N}");
        var client = CreateTraineeClient(member);
        var phones = Scope.ServiceProvider.GetRequiredService<CommunicationDbContext>().DeviceTokens
            .AsNoTracking().Where(t => t.UserId == member);

        (await client.PostAsJsonAsync(url, new { token = phone, platform = "ios" })).EnsureSuccessStatusCode();
        (await phones.CountAsync()).Should().Be(1);

        var signOut = new HttpRequestMessage(HttpMethod.Delete, url) { Content = JsonContent.Create(new { token = phone }) };
        (await client.SendAsync(signOut)).EnsureSuccessStatusCode();
        (await phones.CountAsync()).Should().Be(0);
    }
}
