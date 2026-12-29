using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Events;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Domain.Entities;

public sealed class Payment : Entity
{
    private Payment() { }

    public Guid GymId { get; private set; }
    public Guid MemberId { get; private set; }
    public Money Amount { get; private set; } = default!;
    public PaymentMethod PaymentMethod { get; private set; }
    public PaymentPurpose Purpose { get; private set; }
    public Guid? ReferenceId { get; private set; }
    public PaymentStatus Status { get; private set; }
    public string ReceiptNumber { get; private set; } = default!;
    public Guid RecordedBy { get; private set; }
    public string? VoidReason { get; private set; }

    /// <summary>When it was cancelled; null for the ones cancelled before this was written down.</summary>
    public DateTime? VoidedAt { get; private set; }

    /// <summary>Who cancelled it; null for the ones cancelled before this was written down.</summary>
    public Guid? VoidedBy { get; private set; }

    public DateTime? PaidAt { get; private set; }
    public DateTime CreatedAt { get; private set; }

    /// <summary>Money the gym gave back: written with a minus, so every sum of payments is what the gym kept.</summary>
    public bool IsGivenBack => Amount.Amount < 0m;

    public static Payment Create(PaymentDetails details)
    {
        var payment = Write(details);

        payment.RaiseDomainEvent(new PaymentReceivedDomainEvent(
            payment.Id,
            payment.GymId,
            payment.Amount.Amount));

        return payment;
    }

    /// <summary>The desk gave <see cref="PaymentDetails.Amount"/> back to the member.</summary>
    public static Payment GiveBack(PaymentDetails details) => Write(details with { Amount = details.Amount.Reversed() });

    private static Payment Write(PaymentDetails details) => new()
    {
        Id = details.Id ?? Guid.NewGuid(),
        GymId = details.GymId,
        MemberId = details.MemberId,
        Amount = details.Amount,
        PaymentMethod = details.PaymentMethod,
        Purpose = details.Purpose,
        ReferenceId = details.ReferenceId,
        Status = PaymentStatus.Completed,
        ReceiptNumber = details.ReceiptNumber,
        RecordedBy = details.RecordedBy,
        PaidAt = details.PaidAt ?? DateTime.UtcNow,
        CreatedAt = DateTime.UtcNow
    };

    /// <summary>Written down wrongly, or never received: it stays in the history with the reason, and counts for nothing.</summary>
    public Result Void(string reason, Guid? voidedBy = null)
    {
        if (Status == PaymentStatus.Voided)
            return Result.Failure(Errors.BillingErrors.PaymentAlreadyVoided);

        Status = PaymentStatus.Voided;
        VoidReason = reason;
        VoidedAt = DateTime.UtcNow;
        VoidedBy = voidedBy;

        RaiseDomainEvent(new PaymentVoidedDomainEvent(Id, GymId, reason));

        return Result.Success();
    }
}
