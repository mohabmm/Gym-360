using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Events;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.IntegrationEvents;
using Milestones = GymApp.Modules.Billing.IntegrationEvents.SessionPackageMilestoneReachedIntegrationEvent.Milestones;

namespace GymApp.Modules.Billing.Application.IntegrationEvents;

/// <summary>
/// Publishes the package's newly reached milestones (renewal 3/1 left, trial last session,
/// trial finished) so Communication can notify the trainee, coach and desk. Call after a
/// session is counted and before SaveChanges, so the events commit with the deduction.
/// </summary>
internal static class PackageMilestonePublisher
{
    private static readonly IReadOnlyDictionary<PackageMilestone, string> Names = new Dictionary<PackageMilestone, string>
    {
        [PackageMilestone.RenewalThreeLeft] = Milestones.RenewalThreeLeft,
        [PackageMilestone.RenewalOneLeft] = Milestones.RenewalOneLeft,
        [PackageMilestone.PackageFinished] = Milestones.PackageFinished,
        [PackageMilestone.TrialLastSession] = Milestones.TrialLastSession,
        [PackageMilestone.TrialFinished] = Milestones.TrialFinished,
        [PackageMilestone.TrialFollowUpDay3] = Milestones.TrialFollowUpDay3,
        [PackageMilestone.TrialLastChanceDay12] = Milestones.TrialLastChanceDay12,
    };

    public static void Enqueue(IIntegrationEventPublisher publisher, SessionPackage package)
    {
        var reached = Reached(package);

        foreach (var e in reached)
        {
            publisher.Enqueue(new SessionPackageMilestoneReachedIntegrationEvent(
                e.PackageId,
                e.GymId,
                e.MemberId,
                e.TrainerId,
                Names[e.Milestone],
                e.Remaining,
                package.TotalSessions,
                package.IsTrial));
        }
    }

    /// <summary>
    /// After a session was counted: says what was reached, unless the member already has the next package.
    /// Nobody is asked to buy, or said to have left, after they bought.
    /// </summary>
    public static async Task AnnounceAsync(
        this ISessionPackageRepository packages, SessionPackage package, IIntegrationEventPublisher publisher, CancellationToken cancellationToken)
    {
        PackageClosedPublisher.EnqueueIfClosed(publisher, package);
        if (!Reached(package).Any() || IsAGiftUsedUp(package))
            return;

        var others = (await packages.GetByMemberAsync(package.GymId, package.MemberId, cancellationToken))
            .Where(p => p.Id != package.Id);
        if (!others.Any(p => IsNextAfter(package, p)))
            Enqueue(publisher, package);
    }

    private static IEnumerable<SessionPackageMilestoneReachedDomainEvent> Reached(SessionPackage package) =>
        package.GetDomainEvents().OfType<SessionPackageMilestoneReachedDomainEvent>();

    /// <summary>Sessions the desk gave for free: nothing was bought, so there is nothing to renew.</summary>
    private static bool IsAGiftUsedUp(SessionPackage package) =>
        !package.IsTrial && package.Status == PackageStatus.Exhausted && !PackagePurchase.IsPurchase(package);

    private static bool IsNextAfter(SessionPackage package, SessionPackage other) => package.IsTrial
        ? PackagePurchase.IsPurchase(other) && other.CreatedAt >= package.CreatedAt
        : other is { Status: PackageStatus.Active, RemainingSessions: > 0 };
}
