using GymApp.Modules.Billing.Domain.Enums;

namespace GymApp.Modules.Billing.Domain.ValueObjects;

/// <summary>A recorded payment: who paid, how much, how, for what, and who recorded it.</summary>
public sealed record PaymentDetails
{
    /// <summary>The number the desk's app gave this payment before sending it; null makes a new one.</summary>
    public Guid? Id { get; init; }
    public required Guid GymId { get; init; }
    public required Guid MemberId { get; init; }
    public required Money Amount { get; init; }
    public required PaymentMethod PaymentMethod { get; init; }
    public required PaymentPurpose Purpose { get; init; }
    public required string ReceiptNumber { get; init; }
    public required Guid RecordedBy { get; init; }
    public Guid? ReferenceId { get; init; }

    /// <summary>When it was paid; null means now. Set by the import of old records.</summary>
    public DateTime? PaidAt { get; init; }
}
