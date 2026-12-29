using FluentAssertions;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Events;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Tests.Domain.Billing;

/// <summary>PT module rules on the package: remaining sessions, 3/1 renewal reminders, trial end detection, restore.</summary>
public sealed class SessionPackagePtTests
{
    private static SessionPackage Package(int sessions, bool isTrial = false) =>
        SessionPackage.Create(new SessionPackageDetails
        {
            GymId = Guid.NewGuid(),
            TrainerId = Guid.NewGuid(),
            MemberId = Guid.NewGuid(),
            TemplateId = Guid.Empty,
            Name = isTrial ? "Trial" : "Paid",
            TotalSessions = sessions,
            PricePerSession = Money.Create(isTrial ? 0m : 100m, "EGP"),
            TotalPrice = Money.Create(isTrial ? 0m : sessions * 100m, "EGP"),
            AssignedBy = Guid.NewGuid(),
            IsTrial = isTrial,
        });

    private static List<PackageMilestone> UseAndCollectMilestones(SessionPackage package, int uses)
    {
        var milestones = new List<PackageMilestone>();
        for (var i = 0; i < uses; i++)
        {
            package.ClearDomainEvents();
            package.UseSession(Guid.NewGuid()).IsSuccess.Should().BeTrue();
            milestones.AddRange(package.GetDomainEvents().OfType<SessionPackageMilestoneReachedDomainEvent>().Select(e => e.Milestone));
        }

        return milestones;
    }

    [Fact]
    public void Remaining_sessions_count_down_and_package_is_exhausted_at_zero()
    {
        var package = Package(4);
        UseAndCollectMilestones(package, 1);
        (package.RemainingSessions, package.UsedSessions).Should().Be((3, 1));

        UseAndCollectMilestones(package, 3);

        package.RemainingSessions.Should().Be(0);
        package.UsedSessions.Should().Be(4);
        package.Status.Should().Be(PackageStatus.Exhausted);
        package.ExhaustedAt.Should().NotBeNull();
    }

    [Fact]
    public void Paid_package_is_told_at_three_left_at_one_left_and_when_it_is_used_up()
    {
        var package = Package(8);

        var milestones = UseAndCollectMilestones(package, 8);

        milestones.Should().Equal(PackageMilestone.RenewalThreeLeft, PackageMilestone.RenewalOneLeft, PackageMilestone.PackageFinished);
    }

    [Fact]
    public void Each_reminder_fires_once_even_if_the_count_returns_to_it()
    {
        var package = Package(8);
        var ids = Enumerable.Range(0, 5).Select(_ => Guid.NewGuid()).ToList();
        ids.ForEach(id => package.UseSession(id));          // 3 left → reminder fired
        package.RestoreSession(ids[^1]).IsSuccess.Should().BeTrue(); // back to 4

        var again = UseAndCollectMilestones(package, 3);    // 3, 2, 1 left

        package.RemainingSessions.Should().Be(1);
        again.Should().Equal(PackageMilestone.RenewalOneLeft);
    }

    [Fact]
    public void Trial_alerts_at_last_free_session_and_when_finished_but_never_sends_renewal_reminders()
    {
        var trial = Package(3, isTrial: true);

        var milestones = UseAndCollectMilestones(trial, 3);

        milestones.Should().Equal(PackageMilestone.TrialLastSession, PackageMilestone.TrialFinished);
        trial.ExhaustedAt.Should().NotBeNull();
    }

    [Fact]
    public void One_session_trial_reports_finished_after_its_only_session()
    {
        var trial = Package(1, isTrial: true);

        UseAndCollectMilestones(trial, 1).Should().Equal(PackageMilestone.TrialFinished);
    }

    [Theory]
    [InlineData(false, 3, PackageMilestone.RenewalThreeLeft)]
    [InlineData(false, 1, PackageMilestone.RenewalOneLeft)]
    [InlineData(false, 0, PackageMilestone.PackageFinished)]
    [InlineData(true, 1, PackageMilestone.TrialLastSession)]
    [InlineData(true, 0, PackageMilestone.TrialFinished)]
    public void MilestoneFor_maps_remaining_sessions(bool isTrial, int remaining, PackageMilestone expected)
    {
        SessionPackage.MilestoneFor(isTrial, remaining, total: 8).Should().Be(expected);
    }

    [Theory]
    [InlineData(false, 2)]
    [InlineData(false, 4)]
    [InlineData(true, 3)]
    [InlineData(true, 2)]
    public void MilestoneFor_is_silent_otherwise(bool isTrial, int remaining)
    {
        SessionPackage.MilestoneFor(isTrial, remaining, total: 8).Should().BeNull();
    }

    // 4 bought, 1 done, 3 left: asked to pay again days after paying.
    [Theory]
    [InlineData(4)]
    [InlineData(5)]
    [InlineData(6)]
    public void A_small_package_is_not_up_for_renewal_before_it_is_more_than_half_used(int total)
    {
        UseAndCollectMilestones(Package(total), total).Should().Equal(PackageMilestone.RenewalOneLeft, PackageMilestone.PackageFinished);
    }

    [Fact]
    public void RestoreSession_gives_the_session_back_and_reactivates_an_exhausted_package()
    {
        var package = Package(4);
        UseAndCollectMilestones(package, 3);
        var last = Guid.NewGuid();
        package.UseSession(last);
        package.Status.Should().Be(PackageStatus.Exhausted);

        package.RestoreSession(last).IsSuccess.Should().BeTrue();

        package.RemainingSessions.Should().Be(1);
        package.Status.Should().Be(PackageStatus.Active);
        package.ExhaustedAt.Should().BeNull();
    }

    [Fact]
    public void RestoreSession_is_idempotent_and_ignores_unknown_sessions()
    {
        var package = Package(4);
        var disputed = Guid.NewGuid();
        package.UseSession(disputed);
        package.UseSession(Guid.NewGuid());

        // The other session stays used, so a wrong extra restore would show as 4.
        package.RestoreSession(disputed);
        package.RestoreSession(disputed);
        package.RestoreSession(Guid.NewGuid());

        package.RemainingSessions.Should().Be(3);
        package.UsageHistory.Count(u => u.UsageType == PackageUsageType.Reversed).Should().Be(1);
    }

    // The desk may also give back a late cancel it charged by mistake.
    [Fact]
    public void RestoreSession_gives_back_a_late_cancel_too()
    {
        var package = Package(4);
        var lateCancel = Guid.NewGuid();
        package.RecordLateCancelUsage(lateCancel);

        package.RestoreSession(lateCancel);

        package.RemainingSessions.Should().Be(4);
    }

    [Fact]
    public void Running_low_is_announced_for_paid_packages_only()
    {
        var paid = Package(3);
        var trial = Package(3, isTrial: true);

        paid.UseSession(Guid.NewGuid());
        trial.UseSession(Guid.NewGuid());

        paid.GetDomainEvents().OfType<SessionPackageLowDomainEvent>().Should().ContainSingle();
        trial.GetDomainEvents().OfType<SessionPackageLowDomainEvent>().Should().BeEmpty();
    }
}
