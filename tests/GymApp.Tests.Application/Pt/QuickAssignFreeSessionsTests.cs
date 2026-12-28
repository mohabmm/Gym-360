using GymApp.Common.Application.Messaging;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Commands.SessionPackages;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Tests.Application.Billing;

namespace GymApp.Tests.Application.Pt;

/// <summary>
/// Staff add a member with a coach and any number of free (or paid) sessions.
/// </summary>
public class QuickAssignFreeSessionsTests
{
    private readonly ISessionPackageRepository _packages = Substitute.For<ISessionPackageRepository>();
    private readonly IPaymentRepository _payments = Substitute.For<IPaymentRepository>();
    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly IBillingUnitOfWork _uow = Substitute.For<IBillingUnitOfWork>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly QuickAssignSessionPackageCommandHandler _sut;
    private readonly QuickAssignSessionPackageCommandValidator _validator = new();

    private static readonly Guid GymId = Guid.NewGuid();

    public QuickAssignFreeSessionsTests()
    {
        _flags.IsEnabledAsync(GymId, Arg.Any<string>(), Arg.Any<CancellationToken>())
            .Returns(ci => ci.ArgAt<string>(1) != FeatureKeys.PtAutoExpiry);
        var desk = new SaleDesk(_packages, _payments, _events);
        _sut = new QuickAssignSessionPackageCommandHandler(desk.Rules, desk.Book, _flags, _uow);
    }

    private static QuickAssignSessionPackageCommand Package(int sessions) =>
        new(GymId, Guid.NewGuid(), Guid.NewGuid(), sessions, Guid.NewGuid());

    /// <summary>Six sessions sold for 1200 EGP, paid in cash.</summary>
    private static QuickAssignSessionPackageCommand SixPaid() =>
        Package(6) with { TotalPrice = 1200m, PaymentMethod = "Cash" };

    [Theory]
    [InlineData(0, false)]
    [InlineData(1, true)]
    [InlineData(7, true)]
    [InlineData(100, true)]
    [InlineData(101, false)]
    public void Validator_accepts_any_session_count_from_one_to_one_hundred(int sessions, bool valid)
    {
        _validator.Validate(Package(sessions)).IsValid.Should().Be(valid);
    }

    [Fact]
    public async Task Free_package_keeps_the_coach_and_count_and_records_no_payment()
    {
        SessionPackage? saved = null;
        await _packages.AddAsync(Arg.Do<SessionPackage>(p => saved = p), Arg.Any<CancellationToken>());
        var command = Package(7);

        var result = await _sut.Handle(command, CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        saved!.TrainerId.Should().Be(command.TrainerId);
        saved.TotalSessions.Should().Be(7);
        saved.RemainingSessions.Should().Be(7);
        saved.IsTrial.Should().BeFalse();
        saved.Name.Should().Be("Free: 7 sessions");
        await _payments.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }

    [Fact]
    public async Task Paid_package_is_named_custom_and_records_the_payment()
    {
        SessionPackage? saved = null;
        Payment? payment = null;
        await _packages.AddAsync(Arg.Do<SessionPackage>(p => saved = p), Arg.Any<CancellationToken>());
        await _payments.AddAsync(Arg.Do<Payment>(p => payment = p), Arg.Any<CancellationToken>());
        var command = SixPaid() with { PaymentMethod = "cash" };

        var result = await _sut.Handle(command, CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        saved!.Name.Should().Be("Custom: 6 sessions");
        saved.PricePerSession.Amount.Should().Be(200m);
        payment!.Amount.Amount.Should().Be(1200m);
        payment.PaymentMethod.Should().Be(PaymentMethod.Cash);
        (payment.MemberId, payment.ReferenceId).Should().Be((command.MemberId, saved.Id));
        await _uow.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData("Bitcoin")]
    [InlineData("99")]
    public async Task A_paid_package_with_an_unknown_payment_method_is_refused_and_nothing_is_saved(string method)
    {
        var result = await _sut.Handle(SixPaid() with { PaymentMethod = method }, CancellationToken.None);

        result.Error.Code.Should().Be("Billing.InvalidPaymentMethod");
        await _uow.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    // A free package has nothing to pay, and a priced one without a method is recorded as unpaid.
    [Fact]
    public async Task No_payment_is_recorded_without_both_a_price_and_a_method()
    {
        foreach (var unpaid in new[]
                 {
                     SixPaid() with { TotalPrice = null }, SixPaid() with { PaymentMethod = null }, SixPaid() with { PaymentMethod = " " },
                 })
            (await _sut.Handle(unpaid, CancellationToken.None)).IsSuccess.Should().BeTrue();

        await _payments.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
        await _uow.Received(3).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task The_desks_expiry_date_is_kept_when_auto_expiry_is_on()
    {
        _flags.IsEnabledAsync(GymId, FeatureKeys.PtAutoExpiry, Arg.Any<CancellationToken>()).Returns(true);
        SessionPackage? saved = null;
        await _packages.AddAsync(Arg.Do<SessionPackage>(p => saved = p), Arg.Any<CancellationToken>());
        var endOfRamadan = new DateTime(2027, 3, 9);

        await _sut.Handle(SixPaid() with { ExpiresAt = endOfRamadan }, CancellationToken.None);

        saved!.ExpiresAt.Should().Be(endOfRamadan);
    }

    [Fact]
    public void Validator_needs_the_gym_the_coach_the_member_and_who_sold_it()
    {
        var valid = SixPaid();

        _validator.Validate(valid).IsValid.Should().BeTrue();
        new[]
        {
            valid with { GymId = Guid.Empty }, valid with { TrainerId = Guid.Empty },
            valid with { MemberId = Guid.Empty }, valid with { AssignedBy = Guid.Empty },
            valid with { TotalPrice = -1m },
            valid with { IsTrial = true, TotalPrice = null }, // a trial is free: no payment method
        }.Should().OnlyContain(c => !_validator.Validate(c).IsValid);
    }

    /// <summary>The member still has sessions left with <paramref name="coachId"/>.</summary>
    private void MemberHasSessionsLeftWith(Guid memberId, Guid coachId)
    {
        _packages.HasActivePackageAsync(Arg.Is<PackageOwner>(o => o.MemberId == memberId), Arg.Any<DateTime>(), Arg.Any<CancellationToken>())
            .Returns(true);
        var current = SessionPackage.Create(new SessionPackageDetails
        {
            GymId = GymId,
            TrainerId = coachId,
            MemberId = memberId,
            TemplateId = Guid.Empty,
            Name = "Custom: 8 sessions",
            TotalSessions = 8,
            PricePerSession = Money.Create(150),
            TotalPrice = Money.Create(1200),
            AssignedBy = Guid.NewGuid(),
        });
        _packages.GetActiveByMemberAndTrainerAsync(
                Arg.Is<PackageParticipants>(p => p.MemberId == memberId && p.TrainerId == coachId), Arg.Any<CancellationToken>())
            .Returns(current);
    }

    // Quick-assign used to refuse any member with sessions left, even a renewal with their own coach
    // (the template assign always allowed it). Another coach is still refused, on purpose.
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task While_sessions_are_left_only_a_renewal_with_the_same_coach_is_allowed(bool sameCoach)
    {
        var command = SixPaid();
        MemberHasSessionsLeftWith(command.MemberId, sameCoach ? command.TrainerId : Guid.NewGuid());

        var result = await _sut.Handle(command, CancellationToken.None);

        result.IsSuccess.Should().Be(sameCoach);
        if (!sameCoach)
            result.Error.Should().Be(BillingErrors.CoachAlreadyAssigned);
        await _packages.ReceivedWithAnyArgs(sameCoach ? 1 : 0).AddAsync(default!, default);
    }

    [Fact]
    public async Task A_free_trial_is_still_refused_while_sessions_are_left_with_the_same_coach()
    {
        var trial = Package(2) with { IsTrial = true };
        MemberHasSessionsLeftWith(trial.MemberId, trial.TrainerId);

        var result = await _sut.Handle(trial, CancellationToken.None);

        result.Error.Should().Be(BillingErrors.CoachAlreadyAssigned);
        await _packages.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }
}
