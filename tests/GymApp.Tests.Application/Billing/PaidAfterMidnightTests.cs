using System.Globalization;
using GymApp.Modules.Billing.Application.Queries.Payments;
using GymApp.Modules.Billing.Application.Queries.Revenue;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Gyms.Shared;
using static GymApp.Tests.Application.Billing.BillingSamples;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// Gyms take money after midnight. "December" is December in Cairo: the days used to be cut at
/// UTC midnight (02:00 in Cairo), so 500 EGP paid at 00:30 on the 1st was counted in November.
/// </summary>
public class PaidAfterMidnightTests
{
    private static readonly DateOnly FirstOfDecember = new(2026, 12, 1);
    private static readonly DateOnly LastOfDecember = new(2026, 12, 31);

    private readonly IPaymentRepository _payments = Substitute.For<IPaymentRepository>();

    /// <summary>When the member paid (UTC), and whether that is December at the gym.</summary>
    public sealed record Payday(string PaidAt, bool IsDecember)
    {
        public DateTime At => DateTime.Parse(
            PaidAt, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal);
    }

    public static TheoryData<Payday> Paydays => new()
    {
        new Payday("2026-11-30T21:30:00Z", IsDecember: false), // 30 Nov, 23:30 in Cairo
        new Payday("2026-11-30T22:30:00Z", IsDecember: true), // 1 Dec, 00:30
        new Payday("2026-12-31T21:30:00Z", IsDecember: true), // 31 Dec, 23:30
        new Payday("2026-12-31T22:30:00Z", IsDecember: false), // 1 Jan, 00:30
    };

    [Theory]
    [MemberData(nameof(Paydays))]
    public async Task Decembers_revenue_is_what_was_paid_on_december_days_at_the_gym(Payday payday)
    {
        var paid = payday.At;
        _payments.GetRevenueAsync(
                Gym, Arg.Is<DateTime>(from => from <= paid), Arg.Is<DateTime>(to => to >= paid), Arg.Any<CancellationToken>())
            .Returns(500m);

        var result = await new GetRevenueQueryHandler(_payments)
            .Handle(new GetRevenueQuery(Gym, FirstOfDecember, LastOfDecember), CancellationToken.None);

        result.Value.TotalRevenue.Should().Be(payday.IsDecember ? 500m : 0m);
    }

    // The receipt of a payment taken at 00:30 on the 1st carried the day before.
    [Theory]
    [MemberData(nameof(Paydays))]
    public void A_receipt_carries_the_day_the_gym_took_the_money(Payday payday) =>
        ReceiptNumber.New(payday.At).StartsWith("RCP-202612", StringComparison.Ordinal).Should().Be(payday.IsDecember);

    [Theory]
    [MemberData(nameof(Paydays))]
    public async Task A_coachs_december_sales_are_those_paid_on_december_days_at_the_gym(Payday payday)
    {
        var package = PaidPackage(sessions: 8);
        GymWasPaid(payday.At, forPackage: package.Id);
        var packages = Substitute.For<ISessionPackageRepository>();
        packages.GetByGymAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { package });

        var result = await new GetRevenueByTrainerQueryHandler(_payments, packages)
            .Handle(new GetRevenueByTrainerQuery(Gym, FirstOfDecember, LastOfDecember), CancellationToken.None);

        result.Value.Sum(r => r.TotalRevenue).Should().Be(payday.IsDecember ? 500m : 0m);
    }

    [Theory]
    [MemberData(nameof(Paydays))]
    public async Task The_desks_list_for_december_holds_the_payments_of_december_days_at_the_gym(Payday payday)
    {
        GymWasPaid(payday.At);

        var result = await new GetPaymentsQueryHandler(_payments, NoNames())
            .Handle(new GetPaymentsQuery(Gym, FirstOfDecember, LastOfDecember, 1, 20), CancellationToken.None);

        result.Value.Items.Should().HaveCount(payday.IsDecember ? 1 : 0);
    }

    [Theory]
    [MemberData(nameof(Paydays))]
    public async Task A_member_who_filters_december_sees_what_they_paid_on_december_days_at_the_gym(Payday payday)
    {
        _payments.GetByMemberAsync(Gym, Member, Arg.Any<CancellationToken>()).Returns(new[] { Payment500(payday.At) });
        var members = Substitute.For<IGymMembershipChecker>();
        members.IsActiveMemberAsync(Gym, Member, Arg.Any<CancellationToken>()).Returns(true);

        var result = await new GetMyPaymentsQueryHandler(_payments, members)
            .Handle(new GetMyPaymentsQuery(Member, Gym, FirstOfDecember, LastOfDecember, "All", 1, 20), CancellationToken.None);

        result.Value.Items.Should().HaveCount(payday.IsDecember ? 1 : 0);
    }

    /// <summary>The gym has one payment; the repository gives it back only for a period that holds it.</summary>
    private void GymWasPaid(DateTime paidAt, Guid? forPackage = null) =>
        _payments.GetByGymIdAsync(
                Gym, Arg.Is<DateTime>(from => from <= paidAt), Arg.Is<DateTime>(to => to >= paidAt),
                Arg.Any<int>(), Arg.Any<int>(), Arg.Any<CancellationToken>())
            .Returns(new[] { Payment500(paidAt, forPackage) });

    private static Payment Payment500(DateTime paidAt, Guid? packageId = null) =>
        Payment.Create(new PaymentDetails
        {
            GymId = Gym,
            MemberId = Member,
            Amount = Money.Create(500m),
            PaymentMethod = PaymentMethod.Cash,
            Purpose = PaymentPurpose.SessionPackage,
            ReceiptNumber = "RCP-500",
            RecordedBy = Guid.NewGuid(),
            ReferenceId = packageId,
            PaidAt = paidAt,
        });
}
