using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Billing.Shared;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Records;

/// <summary>Payments, packages and coaches' earnings: each question gets its own gym's, person's and days' money.</summary>
public sealed class MoneyRecordsTests : RecordsTest
{
    private readonly RecordShelf _shelf;

    public MoneyRecordsTests(IntegrationTestWebAppFactory factory) : base(factory) => _shelf = RecordShelf.Of<BillingDbContext>(factory);

    private Payment Paid() => Payment.Create(new PaymentDetails
    {
        GymId = Gym, MemberId = Member, Amount = Money.Create(100m), PaymentMethod = PaymentMethod.Cash, Purpose = PaymentPurpose.Membership,
        ReceiptNumber = $"R-{Guid.NewGuid():N}"[..20], RecordedBy = Another, PaidAt = Noon,
    });

    private SessionPackage Sold(bool free = false) => SessionPackage.Create(new SessionPackageDetails
    {
        GymId = Gym, TrainerId = Coach, MemberId = Member, TemplateId = Another, Name = "10", TotalSessions = 10, IsTrial = free,
        PricePerSession = Money.Create(1m), TotalPrice = Money.Create(10m), AssignedBy = Another, ExpiresAt = Noon.AddYears(2),
    });

    [Fact]
    public async Task Income_counts_the_gyms_completed_payments_of_those_days_with_the_first_and_last_moment()
    {
        await _shelf.PutAsync(Paid, (nameof(Payment.PaidAt), Noon));
        await _shelf.PutAsync(Paid, (nameof(Payment.PaidAt), Noon.AddDays(5)));
        await _shelf.PutNeighboursAsync(Paid,
            (nameof(Payment.GymId), Another), (nameof(Payment.Status), PaymentStatus.Voided),
            (nameof(Payment.PaidAt), Noon.AddSeconds(-1)), (nameof(Payment.PaidAt), Noon.AddDays(5).AddSeconds(1)));

        (await GetService<IPaymentRepository>().GetRevenueAsync(Gym, Noon, Noon.AddDays(5))).Should().Be(200m);
    }

    [Fact]
    public async Task The_payments_page_lists_the_gyms_payments_of_those_days_newest_first()
    {
        var first = await _shelf.PutAsync(Paid);
        // Older rows have no payment day of their own: the day they were written counts.
        var undated = await _shelf.PutAsync(Paid, (nameof(Payment.PaidAt), null), (nameof(Payment.CreatedAt), Noon.AddDays(1)));
        var last = await _shelf.PutAsync(Paid, (nameof(Payment.PaidAt), Noon.AddDays(2)), (nameof(Payment.CreatedAt), Noon.AddDays(-9)));
        await _shelf.PutNeighboursAsync(Paid,
            (nameof(Payment.GymId), Another), (nameof(Payment.PaidAt), Noon.AddSeconds(-1)), (nameof(Payment.PaidAt), Noon.AddDays(2).AddSeconds(1)));
        async Task<IEnumerable<Guid>> PageAsync(int page, int size) =>
            (await GetService<IPaymentRepository>().GetByGymIdAsync(Gym, Noon, Noon.AddDays(2), page, size)).Select(payment => payment.Id);

        (await PageAsync(1, 10)).Should().Equal(last.Id, undated.Id, first.Id);
        (await PageAsync(1, 2)).Should().Equal(last.Id, undated.Id);
        (await PageAsync(2, 2)).Should().Equal(first.Id);
    }

    [Fact]
    public async Task A_members_own_payments_are_theirs_at_that_gym_newest_first()
    {
        var old = await _shelf.PutAsync(Paid);
        var recent = await _shelf.PutAsync(Paid, (nameof(Payment.PaidAt), Noon.AddDays(1)));
        await _shelf.PutNeighboursAsync(Paid, (nameof(Payment.GymId), Another), (nameof(Payment.MemberId), Another));

        (await GetService<IPaymentRepository>().GetByMemberAsync(Gym, Member)).Select(payment => payment.Id).Should().Equal(recent.Id, old.Id);
    }

    private TrainerEarningsRecord Earned() => TrainerEarningsRecord.Create(new TrainerEarningsDetails
    {
        GymId = Gym, TrainerId = Coach, SessionId = Another, MemberId = Member, RateApplied = 150m, EarnedAt = Noon,
    });

    [Fact]
    public async Task A_coach_is_paid_for_their_own_sessions_of_those_days()
    {
        var first = await _shelf.PutAsync(Earned);
        var last = await _shelf.PutAsync(Earned, (nameof(TrainerEarningsRecord.EarnedAt), Noon.AddDays(3)));
        await _shelf.PutNeighboursAsync(Earned,
            (nameof(TrainerEarningsRecord.GymId), Another), (nameof(TrainerEarningsRecord.TrainerId), Another),
            (nameof(TrainerEarningsRecord.EarnedAt), Noon.AddSeconds(-1)), (nameof(TrainerEarningsRecord.EarnedAt), Noon.AddDays(3).AddSeconds(1)));

        (await GetService<ITrainerEarningsRepository>().GetByTrainerAsync(Gym, Coach, Noon, Noon.AddDays(3)))
            .Select(earned => earned.Id).Should().BeEquivalentTo([first.Id, last.Id]);
    }

    [Fact]
    public async Task A_session_is_paid_once_and_taking_it_back_touches_no_other()
    {
        var earned = await _shelf.PutAsync(Earned);
        var other = await _shelf.PutAsync(Earned);
        var earnings = GetService<ITrainerEarningsRepository>();

        (await earnings.ExistsForSessionAsync(Gym, Coach, earned.SessionId)).Should().BeTrue();
        (await earnings.ExistsForSessionAsync(Gym, Coach, Another)).Should().BeFalse();
        (await earnings.ExistsForSessionAsync(Gym, Another, earned.SessionId)).Should().BeFalse();
        (await earnings.ExistsForSessionAsync(Another, Coach, earned.SessionId)).Should().BeFalse();

        await earnings.RemoveForSessionAsync(new PackageSessionRef(Another, earned.SessionId));
        await GetService<BillingDbContext>().SaveChangesAsync();
        (await earnings.ExistsForSessionAsync(Gym, Coach, earned.SessionId)).Should().BeTrue("that was another gym's session");
        await earnings.RemoveForSessionAsync(new PackageSessionRef(Gym, earned.SessionId));
        await GetService<BillingDbContext>().SaveChangesAsync();

        (await earnings.ExistsForSessionAsync(Gym, Coach, earned.SessionId)).Should().BeFalse();
        (await earnings.ExistsForSessionAsync(Gym, Coach, other.SessionId)).Should().BeTrue();
    }

    [Fact]
    public async Task A_member_has_sessions_left_only_in_a_running_package_of_theirs()
    {
        var packages = GetService<ISessionPackageRepository>();
        var now = Noon;
        Task<bool> HasAsync() => packages.HasActivePackageAsync(new PackageOwner(Gym, Member), now);
        await _shelf.PutNeighboursAsync(() => Sold(),
            (nameof(SessionPackage.GymId), Another), (nameof(SessionPackage.MemberId), Another),
            (nameof(SessionPackage.Status), PackageStatus.Expired), (nameof(SessionPackage.RemainingSessions), 0), (nameof(SessionPackage.ExpiresAt), now));
        (await HasAsync()).Should().BeFalse();

        await _shelf.PutAsync(() => Sold(), (nameof(SessionPackage.ExpiresAt), now.AddSeconds(1)), (nameof(SessionPackage.RemainingSessions), 1));

        (await HasAsync()).Should().BeTrue();
    }

    [Fact]
    public async Task Free_sessions_were_given_once_per_member_and_gym()
    {
        var packages = GetService<ISessionPackageRepository>();
        await _shelf.PutNeighboursAsync(() => Sold(free: true), (nameof(SessionPackage.GymId), Another), (nameof(SessionPackage.MemberId), Another));
        await _shelf.PutAsync(() => Sold());
        (await packages.HasTrialAsync(new PackageOwner(Gym, Member))).Should().BeFalse("they only have a paid package here");

        await _shelf.PutAsync(() => Sold(free: true));

        (await packages.HasTrialAsync(new PackageOwner(Gym, Member))).Should().BeTrue();
    }

    [Fact]
    public async Task A_package_sold_twice_is_noticed_by_member_coach_and_moment()
    {
        (string, object?) At(DateTime moment) => (nameof(SessionPackage.CreatedAt), moment);
        var sold = await _shelf.PutAsync(() => Sold(), At(Noon));
        foreach (var other in new[] { nameof(SessionPackage.GymId), nameof(SessionPackage.MemberId), nameof(SessionPackage.TrainerId) })
            await _shelf.PutAsync(() => Sold(), At(Noon), (other, Another));
        await _shelf.PutAsync(() => Sold(), At(Noon.AddSeconds(-1)));

        (await GetService<ISessionPackageRepository>().GetSoldSinceAsync(new PackageParticipants(Gym, Member, Coach), Noon))
            .Select(package => package.Id).Should().Equal(sold.Id);
    }

    [Fact]
    public async Task A_members_coach_is_the_one_of_their_newest_running_package_in_that_gym()
    {
        (string, object?) SoldOn(int day) => (nameof(SessionPackage.CreatedAt), Noon.AddDays(day));
        (string, object?) With(Guid coach) => (nameof(SessionPackage.TrainerId), coach);
        await _shelf.PutAsync(() => Sold(), With(Another), SoldOn(1));
        await _shelf.PutAsync(() => Sold(), With(Coach), SoldOn(2));
        await _shelf.PutAsync(() => Sold(), With(Another), SoldOn(3), (nameof(SessionPackage.Status), PackageStatus.Expired));
        await _shelf.PutAsync(() => Sold(), With(Another), SoldOn(4), (nameof(SessionPackage.MemberId), Another));
        await _shelf.PutAsync(() => Sold(), With(Another), SoldOn(4), (nameof(SessionPackage.GymId), Another));

        (await GetService<ITrainerAssignmentLookup>().GetAssignedTrainersAsync(Member, [Gym]))
            .Should().BeEquivalentTo(new Dictionary<Guid, Guid> { [Gym] = Coach });
    }

    [Fact]
    public async Task A_members_board_marks_only_their_own_free_sessions_that_were_not_taken_back()
    {
        var (trained, late, takenBack, someoneElses) = (Another, Another, Another, Another);
        await _shelf.PutAsync(() =>
        {
            var free = Sold(free: true);
            free.UseSession(trained);
            free.RecordLateCancelUsage(late);
            free.UseSession(takenBack);
            free.RestoreSession(takenBack);
            return free;
        });
        await _shelf.PutAsync(() =>
        {
            var package = Sold();
            package.UseSession(someoneElses);
            return package;
        }, (nameof(SessionPackage.MemberId), Another));

        var board = await GetService<IPtProgressScopeLookup>().GetScopeAsync(Member, Gym);

        board.TrialSessionIds.Should().Equal(trained);
        board.TrialSessionsTotal.Should().Be(10);
        board.HasPaidPackage.Should().BeFalse("the paid one is another member's");
    }

    [Fact]
    public async Task Finished_free_sessions_are_followed_up_when_used_up_since_then()
    {
        (string, object?) Finished(DateTime? at) => (nameof(SessionPackage.ExhaustedAt), at);
        (string, object?) state = (nameof(SessionPackage.Status), PackageStatus.Exhausted);
        var trial = await _shelf.PutAsync(() => Sold(free: true), state, Finished(Noon));
        var paid = await _shelf.PutAsync(() => Sold(), state, Finished(Noon));
        var early = await _shelf.PutAsync(() => Sold(free: true), state, Finished(Noon.AddSeconds(-1)));
        var running = await _shelf.PutAsync(() => Sold(free: true), Finished(null));

        (await GetService<ISessionPackageRepository>().GetFinishedTrialsAsync(Noon)).Select(package => package.Id)
            .Should().Contain(trial.Id).And.NotContain([paid.Id, early.Id, running.Id]);
    }

    [Fact]
    public async Task Plans_and_package_offers_are_the_gyms_own()
    {
        MembershipPlan Plan() => MembershipPlan.Create(new MembershipPlanDetails { GymId = Gym, Name = "Month", DurationDays = 30, Price = Money.Create(900m) });
        SessionPackageTemplate Offer() => SessionPackageTemplate.Create(new SessionPackageTemplateDetails
        {
            GymId = Gym, Name = "12", SessionCount = 12, PricePerSession = Money.Create(1m), TotalPrice = Money.Create(12m),
        });
        var (plan, offer) = (await _shelf.PutAsync(Plan), await _shelf.PutAsync(Offer));
        var retired = await _shelf.PutAsync(Offer, (nameof(SessionPackageTemplate.IsActive), false));
        await _shelf.PutNeighboursAsync(Plan, (nameof(MembershipPlan.GymId), Another));
        await _shelf.PutNeighboursAsync(Offer, (nameof(SessionPackageTemplate.GymId), Another));
        var offers = GetService<ISessionPackageTemplateRepository>();

        (await GetService<IMembershipPlanRepository>().GetByGymIdAsync(Gym)).Select(row => row.Id).Should().Equal(plan.Id);
        (await offers.GetByGymIdAsync(Gym)).Select(row => row.Id).Should().Equal(offer.Id);
        (await offers.GetByGymIdAsync(Gym, includeInactive: true)).Select(row => row.Id).Should().BeEquivalentTo([offer.Id, retired.Id]);
    }

    [Fact]
    public async Task What_the_platform_changed_for_a_gym_is_listed_newest_first_page_by_page()
    {
        PlanChangeLog Change() => PlanChangeLog.Create(new PlanChangeLogDetails { ChangeType = "PlanChanged", ChangedBy = Another, GymId = Gym });
        var changes = new List<Guid>();
        foreach (var day in new[] { 0, 1, 2 })
            changes.Insert(0, (await _shelf.PutAsync(Change, (nameof(PlanChangeLog.ChangedAt), Noon.AddDays(day)))).Id);
        await _shelf.PutNeighboursAsync(Change, (nameof(PlanChangeLog.GymId), Another));
        var log = GetService<IPlanChangeLogRepository>();

        (await log.GetByGymIdAsync(Gym, 1, 2)).Select(change => change.Id).Should().Equal(changes.Take(2));
        (await log.GetByGymIdAsync(Gym, 2, 2)).Select(change => change.Id).Should().Equal(changes.Skip(2));
        var everything = await log.GetAllAsync(1, 5000);
        everything.Select(change => change.ChangedAt).Should().BeInDescendingOrder();
        (await log.GetAllAsync(2, 1)).Single().Id.Should().Be(everything[1].Id);
    }
}
