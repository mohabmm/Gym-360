using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Events;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Domain.Entities;

public sealed partial class SessionPackage : Entity
{
    private readonly List<PackageUsage> _usageHistory = new();

    private SessionPackage() { }

    public Guid GymId { get; private set; }
    public Guid TrainerId { get; private set; }
    public Guid MemberId { get; private set; }
    public Guid TemplateId { get; private set; }
    public string Name { get; private set; } = default!;
    public int TotalSessions { get; private set; }
    public int RemainingSessions { get; private set; }
    public Money PricePerSession { get; private set; } = default!;
    public Money TotalPrice { get; private set; } = default!;
    public PackageStatus Status { get; private set; }
    public DateTime? ExpiresAt { get; private set; }
    public IReadOnlyList<PackageUsage> UsageHistory => _usageHistory.AsReadOnly();
    public Guid AssignedBy { get; private set; }

    /// <summary>The desk said at the sale that the money is still to come.</summary>
    public bool NotPaidYet { get; private set; }

    /// <summary>The coach it was sold with, once its sessions were handed to another coach; null while it is the same one.</summary>
    public Guid? SoldByTrainerId { get; private set; }

    /// <summary>The coach the sale, and every session without a coach of its own, belongs to in the owner's reports.</summary>
    public Guid SoldWith => SoldByTrainerId ?? TrainerId;

    public DateTime CreatedAt { get; private set; }

    /// <summary>Free trial package (pt.trial_sessions).</summary>
    public bool IsTrial { get; private set; }

    /// <summary>When the last session was used (trial end date for conversion tracking).</summary>
    public DateTime? ExhaustedAt { get; private set; }

    /// <summary>Bit set of <see cref="PackageMilestone"/> values already announced, so each fires once.</summary>
    public int MilestonesSent { get; private set; }

    /// <summary>Sessions counted against the package and not reversed.</summary>
    public int UsedSessions => TotalSessions - RemainingSessions - CancelledSessions;

    /// <summary>pt.trial_recap: the coach's plan note for the trainee (trial packages only).</summary>
    public string? RecapNote { get; private set; }

    /// <summary>pt.trial_recap: package size the coach recommends; the desk sets the price.</summary>
    public int? RecommendedSessions { get; private set; }

    /// <summary>pt.trial_recap: when the coach last sent the recap.</summary>
    public DateTime? RecapSentAt { get; private set; }

    public static SessionPackage Create(SessionPackageDetails details)
    {
        var remaining = details.RemainingSessions ?? details.TotalSessions;
        return new SessionPackage
        {
            Id = details.Id ?? Guid.NewGuid(),
            GymId = details.GymId,
            TrainerId = details.TrainerId,
            MemberId = details.MemberId,
            TemplateId = details.TemplateId,
            Name = details.Name,
            TotalSessions = details.TotalSessions,
            RemainingSessions = remaining,
            PricePerSession = details.PricePerSession,
            TotalPrice = details.TotalPrice,
            Status = remaining > 0 ? PackageStatus.Active : PackageStatus.Exhausted,
            ExpiresAt = details.ExpiresAt,
            AssignedBy = details.AssignedBy,
            CreatedAt = DateTime.UtcNow,
            IsTrial = details.IsTrial,
            NotPaidYet = details.NotPaidYet
        };
    }

    /// <summary>
    /// The coach left the gym: the sessions left are trained by another one. The sale and the
    /// sessions already given stay with the coach they were with.
    /// </summary>
    public void HandOverTo(Guid trainerId)
    {
        SoldByTrainerId ??= TrainerId;
        TrainerId = trainerId;
    }

    /// <summary>The coach who gave (or was given back) a session of this package.</summary>
    public Guid CoachOf(PackageUsage usage) => usage.TrainerId ?? SoldWith;

    /// <param name="givenBy">Who trained it, when it is not the coach the package is with now: they left right after.</param>
    public Result UseSession(Guid sessionId, Guid? givenBy = null) =>
        CountSession(sessionId, PackageUsageType.Completed, givenBy ?? TrainerId);

    public Result RecordLateCancelUsage(Guid sessionId, Guid? givenBy = null) =>
        CountSession(sessionId, PackageUsageType.LateCancelled, givenBy ?? TrainerId);

    /// <summary>
    /// Deducts one session for <paramref name="sessionId"/>. Idempotent per usage type: at-least-once
    /// outbox delivery may re-invoke this for a session already counted, and a repeat is a no-op
    /// success so the package is never double-deducted.
    /// </summary>
    private Result CountSession(Guid sessionId, PackageUsageType usageType, Guid givenBy)
    {
        if (_usageHistory.Any(u => u.SessionId == sessionId && u.UsageType == usageType))
            return Result.Success();

        if (Status == PackageStatus.Exhausted)
            return Result.Failure(Errors.BillingErrors.PackageExhausted);

        if (Status == PackageStatus.Expired)
            return Result.Failure(Errors.BillingErrors.PackageExpired);

        if (Status == PackageStatus.Cancelled)
            return CountAfterCancel(PackageUsage.Create(this, sessionId, usageType, givenBy));

        RemainingSessions--;
        _usageHistory.Add(PackageUsage.Create(this, sessionId, usageType, givenBy));

        CheckAndRaiseEvents();

        return Result.Success();
    }

    public void Expire()
    {
        Status = PackageStatus.Expired;
    }

    /// <summary>
    /// pt.trial_recap: the trial's coach sends the trainee a plan. Sent again, it is the
    /// same plan corrected: the latest words win and it stays the plan of the day it was first sent.
    /// </summary>
    public Result SendRecap(Guid trainerId, TrialRecap recap)
    {
        if (!IsTrial)
            return Result.Failure(Errors.BillingErrors.TrialRecapNotATrial);

        if (trainerId != TrainerId)
            return Result.Failure(Errors.BillingErrors.TrialRecapForbidden);

        RecapNote = recap.Note;
        RecommendedSessions = recap.RecommendedSessions;
        RecapSentAt ??= recap.SentAtUtc;
        return Result.Success();
    }

    /// <summary>
    /// pt.trial_followups: marks a post-trial reminder (day 3 / day 12) as due. Raises the
    /// milestone once; returns false when it was already sent or this is not a finished trial.
    /// </summary>
    public bool TryMarkFollowUp(PackageMilestone followUp)
    {
        if (!IsTrial || Status != PackageStatus.Exhausted
            || followUp is not (PackageMilestone.TrialFollowUpDay3 or PackageMilestone.TrialLastChanceDay12)
            || !MarkMilestone(followUp))
            return false;

        RaiseDomainEvent(new SessionPackageMilestoneReachedDomainEvent(Id, GymId, MemberId, TrainerId, followUp, RemainingSessions));
        return true;
    }

    /// <summary>
    /// Gives back a session that was counted for <paramref name="sessionId"/> (the trainee said
    /// "not me" and the desk reversed it). Idempotent; never exceeds the package size.
    /// </summary>
    public Result RestoreSession(Guid sessionId)
    {
        var counted = _usageHistory.Where(u => u.SessionId == sessionId
            && u.UsageType is PackageUsageType.Completed or PackageUsageType.LateCancelled or PackageUsageType.NoShow).ToList();
        var reversed = _usageHistory.Count(u => u.SessionId == sessionId && u.UsageType == PackageUsageType.Reversed);

        if (counted.Count <= reversed || UsedSessions <= 0)
            return Result.Success();

        _usageHistory.Add(PackageUsage.Reversing(this, counted[^1]));
        if (Status == PackageStatus.Cancelled)
        {
            CancelledSessions++;
            return Result.Success();
        }

        RemainingSessions++;

        if (Status == PackageStatus.Exhausted)
        {
            Status = PackageStatus.Active;
            ExhaustedAt = null;
        }

        return Result.Success();
    }

    private void CheckAndRaiseEvents()
    {
        if (RemainingSessions <= 0)
        {
            RemainingSessions = 0;
            Status = PackageStatus.Exhausted;
            ExhaustedAt = DateTime.UtcNow;
            RaiseDomainEvent(new SessionPackageExhaustedDomainEvent(Id, MemberId));
        }
        else if (!IsTrial && RemainingSessions <= 3)
        {
            RaiseDomainEvent(new SessionPackageLowDomainEvent(Id, MemberId, RemainingSessions));
        }

        var milestone = MilestoneFor(IsTrial, RemainingSessions, TotalSessions);
        if (milestone is { } m && MarkMilestone(m))
            RaiseDomainEvent(new SessionPackageMilestoneReachedDomainEvent(Id, GymId, MemberId, TrainerId, m, RemainingSessions));
    }

    /// <summary>
    /// Renewal reminders fire at 3 and at 1 sessions left on paid packages, and once more when they
    /// are used up. The one at 3 waits for a package more than half used: after the first session
    /// of 4 the member has only just paid. Trials
    /// alert when one free session is left and when the trial is used up.
    /// </summary>
    public static PackageMilestone? MilestoneFor(bool isTrial, int remaining, int total) => (isTrial, remaining) switch
    {
        (false, 3) when total > 2 * 3 => PackageMilestone.RenewalThreeLeft,
        (false, 1) => PackageMilestone.RenewalOneLeft,
        (false, 0) => PackageMilestone.PackageFinished,
        (true, 1) => PackageMilestone.TrialLastSession,
        (true, 0) => PackageMilestone.TrialFinished,
        _ => null,
    };

    private bool MarkMilestone(PackageMilestone milestone)
    {
        var bit = 1 << (int)milestone;
        if ((MilestonesSent & bit) != 0)
            return false;

        MilestonesSent |= bit;
        return true;
    }
}
