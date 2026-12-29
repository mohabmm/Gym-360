using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Domain.Entities;

/// <summary>A sale that was wrong: what was left of it is cancelled, or only its price is put right.</summary>
public sealed partial class SessionPackage
{
    /// <summary>Sessions nobody will take any more, because the desk cancelled what was left.</summary>
    public int CancelledSessions { get; private set; }

    public DateTime? CancelledAt { get; private set; }
    public Guid? CancelledBy { get; private set; }
    public string? CancelReason { get; private set; }

    /// <summary>The price it was sold for at first, once the desk put the price right; null while it was not touched.</summary>
    public decimal? PriceBefore { get; private set; }

    public DateTime? PriceCorrectedAt { get; private set; }
    public Guid? PriceCorrectedBy { get; private set; }
    public string? PriceCorrectionReason { get; private set; }

    /// <summary>
    /// How often its money was written: received, given back, put right, or the price changed. Two people
    /// writing at the same moment both change it, so the second to save looks again.
    /// </summary>
    public int MoneyChanges { get; private set; }

    /// <summary>Money is about to be written for it.</summary>
    public void WriteMoney() => MoneyChanges++;

    /// <summary>
    /// What the member pays for it in the end: its price or, once cancelled, the sessions they took at the
    /// package's own price per session.
    /// </summary>
    public decimal AmountDue => Status == PackageStatus.Cancelled ? ValueOfSessionsTaken : TotalPrice.Amount;

    /// <summary>From the whole price, not from the rounded price of one session: 3 of 12 for 2,000 are 500.</summary>
    public decimal ValueOfSessionsTaken =>
        Math.Round(TotalPrice.Amount * UsedSessions / TotalSessions, 2, MidpointRounding.AwayFromZero);

    /// <summary>Cancelled before anybody trained: as if it was never sold.</summary>
    public bool WasNeverUsed => Status == PackageStatus.Cancelled && UsedSessions == 0;

    /// <summary>Cancels what is left. The sessions taken stay counted, for the package, the coach and the reports.</summary>
    public Result Cancel(PackageCorrection correction)
    {
        if (Status == PackageStatus.Cancelled)
            return Result.Failure(BillingErrors.PackageAlreadyCancelled);

        if (Status != PackageStatus.Active || RemainingSessions <= 0)
            return Result.Failure(BillingErrors.NothingLeftToCancel);

        CancelledSessions = RemainingSessions;
        RemainingSessions = 0;
        Status = PackageStatus.Cancelled;
        CancelledAt = DateTime.UtcNow;
        CancelledBy = correction.StaffId;
        CancelReason = correction.Reason;
        return Result.Success();
    }

    /// <summary>Only the price was wrong: the package goes on with the right one.</summary>
    public Result CorrectPrice(Money totalPrice, PackageCorrection correction)
    {
        if (Status == PackageStatus.Cancelled)
            return Result.Failure(BillingErrors.PackageAlreadyCancelled);

        if (IsTrial)
            return Result.Failure(BillingErrors.TrialHasNoPrice);

        // Written down as a gift, but sold: from now on its money is still to come.
        NotPaidYet |= TotalPrice.Amount == 0m;
        PriceBefore ??= TotalPrice.Amount;
        WriteMoney();
        TotalPrice = totalPrice;
        PricePerSession = Money.Create(
            Math.Round(totalPrice.Amount / TotalSessions, 2, MidpointRounding.AwayFromZero), totalPrice.Currency);
        PriceCorrectedAt = DateTime.UtcNow;
        PriceCorrectedBy = correction.StaffId;
        PriceCorrectionReason = correction.Reason;
        return Result.Success();
    }

    /// <summary>A session recorded just before the cancel, heard of just after it: it did happen, so it was not cancelled.</summary>
    private Result CountAfterCancel(PackageUsage usage)
    {
        if (CancelledSessions == 0)
            return Result.Failure(BillingErrors.PackageAlreadyCancelled);

        CancelledSessions--;
        _usageHistory.Add(usage);
        return Result.Success();
    }
}
