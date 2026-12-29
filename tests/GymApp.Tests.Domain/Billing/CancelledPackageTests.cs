using FluentAssertions;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Tests.Domain.Billing;

/// <summary>
/// D-21. A package sold by mistake: reception cancels what is left of it. The sessions already taken
/// stay counted, and only they are still to be paid.
/// </summary>
public sealed class CancelledPackageTests
{
    private static readonly Guid Noha = Guid.NewGuid();

    /// <summary>Ten sessions for 2,000 with <paramref name="taken"/> of them used.</summary>
    private static SessionPackage TenFor2000(int taken, decimal price = 2000m)
    {
        var package = SessionPackage.Create(new SessionPackageDetails
        {
            GymId = Guid.NewGuid(),
            TrainerId = Guid.NewGuid(),
            MemberId = Guid.NewGuid(),
            TemplateId = Guid.Empty,
            Name = "10",
            TotalSessions = 10,
            PricePerSession = Money.Create(price / 10),
            TotalPrice = Money.Create(price),
            AssignedBy = Guid.NewGuid(),
        });
        for (var i = 0; i < taken; i++)
            package.UseSession(Guid.NewGuid());
        return package;
    }

    private static PackageCorrection SoldByMistake => new("اتباعت غلط", Noha);

    [Fact]
    public void Only_what_is_left_is_cancelled_and_the_sessions_taken_stay_counted()
    {
        var package = TenFor2000(taken: 3);

        package.Cancel(SoldByMistake).IsSuccess.Should().BeTrue();

        package.Status.Should().Be(PackageStatus.Cancelled);
        (package.CancelledSessions, package.UsedSessions, package.RemainingSessions).Should().Be((7, 3, 0));
        (package.CancelledBy, package.CancelReason).Should().Be((Noha, "اتباعت غلط"));
        package.CancelledAt.Should().NotBeNull();
    }

    [Theory]
    [InlineData(0, 0)]
    [InlineData(3, 600)]
    public void What_is_to_be_paid_becomes_the_value_of_the_sessions_taken(int taken, decimal due)
    {
        var package = TenFor2000(taken);
        package.AmountDue.Should().Be(2000m);

        package.Cancel(SoldByMistake);

        package.AmountDue.Should().Be(due);
        package.TotalPrice.Amount.Should().Be(2000m, "what it was sold for stays written");
    }

    // 12 sessions for 2,000 are 166.67 each on paper: three of them are 500, not 500.01.
    [Fact]
    public void A_price_that_does_not_divide_evenly_leaves_no_odd_piastres()
    {
        var package = SessionPackage.Create(new SessionPackageDetails
        {
            GymId = Guid.NewGuid(), TrainerId = Guid.NewGuid(), MemberId = Guid.NewGuid(), TemplateId = Guid.Empty, Name = "12",
            TotalSessions = 12, RemainingSessions = 9, PricePerSession = Money.Create(166.67m), TotalPrice = Money.Create(2000m),
            AssignedBy = Guid.NewGuid(),
        });

        package.Cancel(SoldByMistake);

        package.AmountDue.Should().Be(500m);
    }

    [Fact]
    public void A_package_that_is_used_up_has_nothing_to_cancel_and_a_cancelled_one_is_not_cancelled_again()
    {
        var finished = TenFor2000(taken: 10);
        finished.Cancel(SoldByMistake).Error.Should().Be(BillingErrors.NothingLeftToCancel);

        var cancelled = TenFor2000(taken: 3);
        cancelled.Cancel(SoldByMistake);
        cancelled.Cancel(new PackageCorrection("تاني", Guid.NewGuid())).Error.Should().Be(BillingErrors.PackageAlreadyCancelled);
        cancelled.CancelReason.Should().Be("اتباعت غلط");
    }

    // The coach recorded it a moment before the desk cancelled; the package hears of it a moment after.
    [Fact]
    public void A_session_recorded_just_before_the_cancel_is_still_counted()
    {
        var package = TenFor2000(taken: 3);
        package.Cancel(SoldByMistake);

        package.UseSession(Guid.NewGuid()).IsSuccess.Should().BeTrue();

        (package.CancelledSessions, package.UsedSessions, package.Status).Should().Be((6, 4, PackageStatus.Cancelled));
    }

    [Fact]
    public void A_session_taken_back_after_the_cancel_does_not_open_the_package_again()
    {
        var session = Guid.NewGuid();
        var package = TenFor2000(taken: 2);
        package.UseSession(session);
        package.Cancel(SoldByMistake);

        package.RestoreSession(session);

        (package.CancelledSessions, package.UsedSessions, package.RemainingSessions, package.Status)
            .Should().Be((8, 2, 0, PackageStatus.Cancelled));
        package.AmountDue.Should().Be(400m);
    }

    [Fact]
    public void Only_the_price_was_wrong_so_it_is_put_right_and_the_package_goes_on()
    {
        var package = TenFor2000(taken: 3);

        package.CorrectPrice(Money.Create(1500m), new PackageCorrection("السعر اتكتب غلط", Noha)).IsSuccess.Should().BeTrue();

        (package.TotalPrice.Amount, package.PricePerSession.Amount, package.AmountDue).Should().Be((1500m, 150m, 1500m));
        (package.PriceBefore, package.PriceCorrectedBy, package.PriceCorrectionReason).Should().Be((2000m, Noha, "السعر اتكتب غلط"));
        package.RemainingSessions.Should().Be(7);
    }

    [Fact]
    public void Sessions_written_down_as_a_gift_that_were_sold_are_owed_from_then_on()
    {
        var gift = TenFor2000(taken: 0, price: 0m);

        gift.CorrectPrice(Money.Create(1800m), SoldByMistake);

        gift.NotPaidYet.Should().BeTrue();
    }

    [Fact]
    public void The_price_of_a_cancelled_package_stays()
    {
        var cancelled = TenFor2000(taken: 3);
        cancelled.Cancel(SoldByMistake);
        cancelled.CorrectPrice(Money.Create(100m), SoldByMistake).Error.Should().Be(BillingErrors.PackageAlreadyCancelled);
    }

    [Fact]
    public void Money_given_back_is_a_payment_the_other_way()
    {
        var back = Payment.GiveBack(new PaymentDetails
        {
            GymId = Guid.NewGuid(), MemberId = Guid.NewGuid(), Amount = Money.Create(1400m), PaymentMethod = PaymentMethod.Cash,
            Purpose = PaymentPurpose.SessionPackage, ReceiptNumber = "R-1", RecordedBy = Noha,
        });

        (back.Amount.Amount, back.IsGivenBack, back.Status).Should().Be((-1400m, true, PaymentStatus.Completed));
        back.GetDomainEvents().Should().BeEmpty("nobody is told that money was received");
    }
}
