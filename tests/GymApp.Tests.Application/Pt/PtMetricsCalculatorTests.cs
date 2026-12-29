using GymApp.Modules.Billing.Application.Services;

namespace GymApp.Tests.Application.Pt;

public class PtMetricsCalculatorTests
{
    private static readonly DateTime From = new(2026, 11, 1, 0, 0, 0, DateTimeKind.Utc);
    private static readonly DateTime To = new(2026, 12, 1, 0, 0, 0, DateTimeKind.Utc);
    private static readonly PtPeriod November = new(From, To);
    private static readonly Guid CoachA = Guid.NewGuid();
    private static readonly Guid CoachB = Guid.NewGuid();

    private static PtPackageFact Trial(Guid member, Guid coach, DateTime start, DateTime? finished) =>
        new(Guid.NewGuid(), new PtPackagePeople(member, coach), IsTrial: true, new PtPackageLife(start, finished));

    private static PtPackageFact Paid(Guid member, Guid coach, DateTime bought) =>
        new(Guid.NewGuid(), new PtPackagePeople(member, coach), IsTrial: false, new PtPackageLife(bought, null));

    private static PtCoachMetrics For(IReadOnlyList<PtCoachMetrics> rows, Guid coach) => rows.Single(r => r.TrainerId == coach);

    [Fact]
    public void Conversion_is_credited_to_the_trial_coach_even_if_another_coach_sells_the_package()
    {
        var member = Guid.NewGuid();
        var trial = Trial(member, CoachA, From.AddDays(1), From.AddDays(5));
        var packages = new[] { trial, Paid(member, CoachB, From.AddDays(10)) };

        var rows = PtMetricsCalculator.ByCoach(packages, Array.Empty<PtUsageFact>(), November);

        For(rows, CoachA).TrialsFinished.Should().Be(1);
        For(rows, CoachA).TrialsConverted.Should().Be(1);
        For(rows, CoachA).ConversionRate.Should().Be(100m);
        For(rows, CoachB).TrialsConverted.Should().Be(0);
        For(rows, CoachB).NewPaidPackages.Should().Be(1);
    }

    [Fact]
    public void Purchase_after_the_14_day_window_is_not_a_conversion()
    {
        var member = Guid.NewGuid();
        var finished = From.AddDays(2);
        var packages = new[] { Trial(member, CoachA, From, finished), Paid(member, CoachA, finished.AddDays(15)) };

        var rows = PtMetricsCalculator.ByCoach(packages, Array.Empty<PtUsageFact>(), November);

        For(rows, CoachA).TrialsConverted.Should().Be(0);
        For(rows, CoachA).ConversionRate.Should().Be(0m);
    }

    [Fact]
    public void Buying_before_the_trial_ends_counts_as_converted()
    {
        var member = Guid.NewGuid();
        var packages = new[] { Trial(member, CoachA, From, From.AddDays(6)), Paid(member, CoachA, From.AddDays(3)) };

        For(PtMetricsCalculator.ByCoach(packages, Array.Empty<PtUsageFact>(), November), CoachA)
            .TrialsConverted.Should().Be(1);
    }

    [Fact]
    public void Conversion_rate_is_per_coach()
    {
        var converted = Guid.NewGuid();
        var lost1 = Guid.NewGuid();
        var lost2 = Guid.NewGuid();
        var packages = new[]
        {
            Trial(converted, CoachA, From, From.AddDays(1)),
            Paid(converted, CoachA, From.AddDays(2)),
            Trial(lost1, CoachA, From, From.AddDays(1)),
            Trial(lost2, CoachA, From, From.AddDays(1)),
        };

        For(PtMetricsCalculator.ByCoach(packages, Array.Empty<PtUsageFact>(), November), CoachA)
            .ConversionRate.Should().Be(33.3m);
    }

    [Fact]
    public void Second_paid_package_is_a_renewal()
    {
        var member = Guid.NewGuid();
        var packages = new[] { Paid(member, CoachA, From.AddDays(-20)), Paid(member, CoachA, From.AddDays(4)) };

        var row = For(PtMetricsCalculator.ByCoach(packages, Array.Empty<PtUsageFact>(), November), CoachA);

        row.Renewals.Should().Be(1);
        row.NewPaidPackages.Should().Be(0);
    }

    [Fact]
    public void Packages_sold_are_the_paid_packages_of_the_period_under_each_coach_and_trials_do_not_count()
    {
        var returning = Guid.NewGuid();
        var packages = new[]
        {
            Paid(Guid.NewGuid(), CoachA, From.AddDays(3)),          // new
            Paid(returning, CoachA, From.AddDays(-40)),             // sold before the period
            Paid(returning, CoachA, From.AddDays(5)),               // renewal in the period
            Trial(Guid.NewGuid(), CoachA, From.AddDays(1), null),   // a free trial is not a sale
            Paid(Guid.NewGuid(), CoachA, To.AddDays(1)),            // sold after the period
            Paid(Guid.NewGuid(), CoachB, From.AddDays(2)),
        };

        var rows = PtMetricsCalculator.ByCoach(packages, Array.Empty<PtUsageFact>(), November);

        var a = For(rows, CoachA);
        (a.NewPaidPackages + a.Renewals).Should().Be(2);
        a.NewPaidPackages.Should().Be(1);
        a.Renewals.Should().Be(1);
        var b = For(rows, CoachB);
        (b.NewPaidPackages + b.Renewals).Should().Be(1);
    }

    // A gift is no purchase history, so the real purchase after it is a new package; an imported
    // package was bought before the gym joined, so the purchase after it is a renewal.
    [Theory]
    [InlineData(PtPackageKind.Free, 1, 0)]
    [InlineData(PtPackageKind.Imported, 0, 1)]
    public void A_free_or_imported_package_is_not_a_sale_and_only_the_purchase_after_it_counts(
        PtPackageKind earlierKind, int expectedNew, int expectedRenewals)
    {
        var member = Guid.NewGuid();
        var earlier = Paid(member, CoachA, From.AddDays(1)) with { Kind = earlierKind };
        var packages = new[] { earlier, Paid(member, CoachA, From.AddDays(6)) };

        var row = For(PtMetricsCalculator.ByCoach(packages, Array.Empty<PtUsageFact>(), November), CoachA);

        row.NewPaidPackages.Should().Be(expectedNew);
        row.Renewals.Should().Be(expectedRenewals);
    }

    [Fact]
    public void A_coach_who_only_gave_free_sessions_sold_nothing()
    {
        var gift = Paid(Guid.NewGuid(), CoachA, From.AddDays(1)) with { Kind = PtPackageKind.Free };

        PtMetricsCalculator.ByCoach(new[] { gift }, Array.Empty<PtUsageFact>(), November).Should().BeEmpty();
    }

    [Fact]
    public void Coaches_are_listed_best_seller_first_and_sessions_break_ties()
    {
        var busy = Paid(Guid.NewGuid(), CoachA, From.AddDays(-30));   // sold nothing in the period, many sessions
        var coachC = Guid.NewGuid();
        var packages = new[]
        {
            busy,
            Paid(Guid.NewGuid(), CoachB, From.AddDays(1)),
            Paid(Guid.NewGuid(), CoachB, From.AddDays(2)),
            Paid(Guid.NewGuid(), coachC, From.AddDays(-30)),
        };
        var usages = new[]
        {
            new PtUsageFact(busy.PackageId, Guid.NewGuid(), From.AddDays(1), false),
            new PtUsageFact(busy.PackageId, Guid.NewGuid(), From.AddDays(2), false),
            new PtUsageFact(busy.PackageId, Guid.NewGuid(), From.AddDays(3), false),
            new PtUsageFact(packages[3].PackageId, Guid.NewGuid(), From.AddDays(1), false),
        };

        var rows = PtMetricsCalculator.ByCoach(packages, usages, November);

        rows.Select(r => r.TrainerId).Should().Equal(CoachB, CoachA, coachC);
    }

    [Fact]
    public void Sessions_logged_count_the_period_and_subtract_reversals()
    {
        var package = Paid(Guid.NewGuid(), CoachA, From.AddDays(-30));
        var reversedSession = Guid.NewGuid();
        var usages = new[]
        {
            new PtUsageFact(package.PackageId, Guid.NewGuid(), From.AddDays(-1), false), // before period
            new PtUsageFact(package.PackageId, Guid.NewGuid(), From.AddDays(1), false),
            new PtUsageFact(package.PackageId, reversedSession, From.AddDays(2), false),
            new PtUsageFact(package.PackageId, reversedSession, From.AddDays(3), true),
            new PtUsageFact(package.PackageId, Guid.NewGuid(), From.AddDays(4), false),
        };

        For(PtMetricsCalculator.ByCoach(new[] { package }, usages, November), CoachA).SessionsLogged.Should().Be(2);
    }

    [Fact]
    public void Not_converted_lists_finished_trials_without_any_later_paid_package()
    {
        var now = From.AddDays(20);
        var lost = Guid.NewGuid();
        var won = Guid.NewGuid();
        var cameBackLate = Guid.NewGuid();
        var stillOnTrial = Guid.NewGuid();
        var packages = new[]
        {
            Trial(lost, CoachA, From, From.AddDays(2)),
            Trial(won, CoachA, From, From.AddDays(2)),
            Paid(won, CoachA, From.AddDays(3)),
            Trial(cameBackLate, CoachA, From.AddDays(-30), From.AddDays(-20)),
            Paid(cameBackLate, CoachA, From.AddDays(10)), // after the 14 days, but bought: nobody to call
            Trial(stillOnTrial, CoachA, From, finished: null),
        };

        var rows = PtMetricsCalculator.NotConverted(packages, now);

        rows.Should().ContainSingle();
        rows[0].MemberId.Should().Be(lost);
        rows[0].DaysSinceFinished.Should().Be(18);
        rows[0].ConversionWindowClosed.Should().BeTrue();
    }

    [Fact]
    public void Paid_package_bought_before_the_trial_does_not_convert_it()
    {
        var member = Guid.NewGuid();
        var packages = new[] { Paid(member, CoachA, From.AddDays(-60)), Trial(member, CoachA, From, From.AddDays(2)) };

        PtMetricsCalculator.NotConverted(packages, From.AddDays(5)).Should().ContainSingle();
    }

    // The desk gives "Free: 2 sessions" after a trial: nothing was bought, so the trial is not
    // converted and the trainee stays on the "finished trial, did not buy" list.
    [Fact]
    public void Free_sessions_after_a_trial_do_not_convert_it()
    {
        var member = Guid.NewGuid();
        var gift = Paid(member, CoachA, From.AddDays(3)) with { Kind = PtPackageKind.Free };
        var packages = new[] { Trial(member, CoachA, From, From.AddDays(2)), gift };

        For(PtMetricsCalculator.ByCoach(packages, Array.Empty<PtUsageFact>(), November), CoachA)
            .TrialsConverted.Should().Be(0);
        PtMetricsCalculator.NotConverted(packages, From.AddDays(5)).Should().ContainSingle(t => t.MemberId == member);
    }

    [Fact]
    public void A_package_imported_after_the_trial_still_converts_it()
    {
        var member = Guid.NewGuid();
        var imported = Paid(member, CoachA, From.AddDays(3)) with { Kind = PtPackageKind.Imported };
        var packages = new[] { Trial(member, CoachA, From, From.AddDays(2)), imported };

        PtMetricsCalculator.NotConverted(packages, From.AddDays(5)).Should().BeEmpty();
    }

    // A month is midnight to midnight: what happens on the first instant of the 1st belongs to the
    // new month, and never to both.
    [Fact]
    public void The_first_instant_of_a_month_counts_in_that_month_only()
    {
        var sold = Paid(Guid.NewGuid(), CoachA, From);
        var trial = Trial(Guid.NewGuid(), CoachA, From.AddDays(-5), finished: From);
        var usage = new PtUsageFact(sold.PackageId, Guid.NewGuid(), From, IsReversal: false);

        var thisMonth = PtMetricsCalculator.ByCoach(new[] { sold, trial }, new[] { usage }, November);
        var monthBefore = PtMetricsCalculator.ByCoach(new[] { sold, trial }, new[] { usage }, new PtPeriod(From.AddMonths(-1), From));

        var row = For(thisMonth, CoachA);
        (row.NewPaidPackages, row.TrialsFinished, row.SessionsLogged).Should().Be((1, 1, 1));
        monthBefore.Should().BeEmpty();
    }

    [Fact]
    public void Renewals_count_towards_best_seller_like_new_packages()
    {
        var loyal = Guid.NewGuid();
        var packages = new[]
        {
            Paid(loyal, CoachA, From.AddDays(-40)),
            Paid(loyal, CoachA, From.AddDays(1)),
            Paid(loyal, CoachA, From.AddDays(20)),              // CoachA: two renewals
            Paid(Guid.NewGuid(), CoachB, From.AddDays(1)),      // CoachB: one new
        };

        var rows = PtMetricsCalculator.ByCoach(packages, Array.Empty<PtUsageFact>(), November);

        rows.Select(r => r.TrainerId).Should().Equal(CoachA, CoachB);
    }

    // An old package from last year does not cancel the purchase made after this trial.
    [Fact]
    public void One_purchase_after_the_trial_converts_it_whatever_was_bought_before()
    {
        var member = Guid.NewGuid();
        var packages = new[]
        {
            Paid(member, CoachA, From.AddDays(-300)),
            Trial(member, CoachA, From, From.AddDays(2)),
            Paid(member, CoachA, From.AddDays(2) + PtMetricsCalculator.ConversionWindow), // the last moment
        };

        For(PtMetricsCalculator.ByCoach(packages, Array.Empty<PtUsageFact>(), November), CoachA)
            .TrialsConverted.Should().Be(1);
    }

    [Fact]
    public void The_follow_up_list_starts_with_the_trial_that_ended_last_and_is_still_open()
    {
        var older = Trial(Guid.NewGuid(), CoachA, From, From.AddDays(2));
        var recent = Trial(Guid.NewGuid(), CoachA, From, From.AddDays(17));

        var rows = PtMetricsCalculator.NotConverted(new[] { older, recent }, From.AddDays(20));

        rows.Select(r => (r.MemberId, r.DaysSinceFinished, r.ConversionWindowClosed)).Should().Equal(
            (recent.MemberId, 3, false), (older.MemberId, 18, true));
    }
}
