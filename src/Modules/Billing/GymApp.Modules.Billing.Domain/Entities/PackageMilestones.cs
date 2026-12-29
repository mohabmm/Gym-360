using GymApp.Modules.Billing.Domain.Events;

namespace GymApp.Modules.Billing.Domain.Entities;

/// <summary>Which number of sessions left is news.</summary>
public static class PackageMilestones
{
    /// <summary>
    /// Renewal reminders fire at 3 and at 1 sessions left on paid packages, and once more when they
    /// are used up. The one at 3 waits for a package more than half used: after the first session
    /// of 4 the member has only just paid. Trials
    /// alert when one free session is left and when the trial is used up.
    /// </summary>
    public static PackageMilestone? For(bool isTrial, int remaining, int total) => (isTrial, remaining) switch
    {
        (false, 3) when total > 2 * 3 => PackageMilestone.RenewalThreeLeft,
        (false, 1) => PackageMilestone.RenewalOneLeft,
        (false, 0) => PackageMilestone.PackageFinished,
        (true, 1) => PackageMilestone.TrialLastSession,
        (true, 0) => PackageMilestone.TrialFinished,
        _ => null,
    };
}
