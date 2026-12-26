using GymApp.Modules.Billing.Application.Queries.MemberBalance;
using GymApp.Modules.Billing.Application.Queries.Revenue;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Tests.Application.Billing;

/// <summary>Totals built from payments: a member's balance and revenue per coach.</summary>
public class PaymentTotalsTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();

    private readonly IPaymentRepository _payments = Substitute.For<IPaymentRepository>();
    private readonly ISessionPackageRepository _packages = Substitute.For<ISessionPackageRepository>();

    private static Payment Paid(decimal amount, Guid? packageId = null, bool voided = false)
    {
        var payment = Payment.Create(new PaymentDetails
        {
            GymId = Gym,
            MemberId = Member,
            Amount = Money.Create(amount),
            PaymentMethod = PaymentMethod.Cash,
            Purpose = PaymentPurpose.SessionPackage,
            ReceiptNumber = $"RCP-{Guid.NewGuid():N}",
            RecordedBy = Guid.NewGuid(),
            ReferenceId = packageId,
        });
        if (voided)
            payment.Void("Duplicate");
        return payment;
    }

    private static SessionPackage PackageWith(Guid coachId) =>
        SessionPackage.Create(new SessionPackageDetails
        {
            GymId = Gym,
            TrainerId = coachId,
            MemberId = Member,
            TemplateId = Guid.Empty,
            Name = "Custom: 8 sessions",
            TotalSessions = 8,
            PricePerSession = Money.Create(150m),
            TotalPrice = Money.Create(1200m),
            AssignedBy = Guid.NewGuid(),
        });

    // The net used to be paid minus voided, but a voided payment is not in "paid" to begin with.
    [Fact]
    public async Task A_voided_payment_is_left_out_of_the_members_net_balance_once_not_twice()
    {
        _payments.GetByMemberAsync(Gym, Member, Arg.Any<CancellationToken>())
            .Returns(new[] { Paid(600m), Paid(400m), Paid(200m, voided: true), Paid(100m, voided: true) });
        _packages.GetByMemberAsync(Gym, Member, Arg.Any<CancellationToken>()).Returns(Array.Empty<SessionPackage>());

        var result = await new GetMemberBalanceQueryHandler(_payments, _packages)
            .Handle(new GetMemberBalanceQuery(Gym, Member), CancellationToken.None);

        result.Value.TotalPaid.Should().Be(1000m);
        result.Value.TotalVoided.Should().Be(300m);
        result.Value.NetBalance.Should().Be(1000m);
    }

    [Fact]
    public async Task The_members_sessions_left_add_up_over_the_packages_still_running()
    {
        var firstMonth = PackageWith(Guid.NewGuid());
        firstMonth.UseSession(Guid.NewGuid());
        _payments.GetByMemberAsync(Gym, Member, Arg.Any<CancellationToken>()).Returns(Array.Empty<Payment>());
        _packages.GetByMemberAsync(Gym, Member, Arg.Any<CancellationToken>())
            .Returns(new[] { firstMonth, PackageWith(Guid.NewGuid()), PackageWith(Guid.NewGuid()).UsedUp() });

        var result = await new GetMemberBalanceQueryHandler(_payments, _packages)
            .Handle(new GetMemberBalanceQuery(Gym, Member), CancellationToken.None);

        (result.Value.ActivePackageCount, result.Value.TotalRemainingSessions).Should().Be((2, 15));
    }

    // Revenue used to be grouped by the package a payment paid for, with the package id as "trainer".
    [Fact]
    public async Task Revenue_by_trainer_adds_up_each_coachs_packages_under_the_coach()
    {
        var coach = Guid.NewGuid();
        var otherCoach = Guid.NewGuid();
        var first = PackageWith(coach);
        var second = PackageWith(coach);
        var others = PackageWith(otherCoach);
        _packages.GetByGymAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { first, second, others });
        _payments.GetByGymIdAsync(Gym, default, default, default, default, default).ReturnsForAnyArgs(new[]
        {
            Paid(1200m, first.Id), Paid(800m, second.Id), Paid(500m, others.Id), Paid(999m, second.Id, voided: true),
            Paid(350m), Paid(450m, Guid.NewGuid()), // no package, or one we no longer have: nobody's sale
        });
        var month = new DateOnly(2026, 12, 1);

        var result = await new GetRevenueByTrainerQueryHandler(_payments, _packages)
            .Handle(new GetRevenueByTrainerQuery(Gym, month, month.AddDays(30)), CancellationToken.None);

        result.Value.Select(r => (r.TrainerId, r.TotalRevenue)).Should().BeEquivalentTo(new[]
        {
            (coach, 2000m), (otherCoach, 500m),
        });
    }
}
