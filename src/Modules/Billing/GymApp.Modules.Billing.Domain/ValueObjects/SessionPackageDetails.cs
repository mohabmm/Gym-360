namespace GymApp.Modules.Billing.Domain.ValueObjects;

/// <summary>A PT session package assigned to a member: trainer, size, pricing and expiry.</summary>
public sealed record SessionPackageDetails
{
    /// <summary>Given so that one row of an imported sheet, or one sale sent twice, is one package (<see cref="PackageSale"/>); null makes a new one.</summary>
    public Guid? Id { get; init; }

    public required Guid GymId { get; init; }
    public required Guid TrainerId { get; init; }
    public required Guid MemberId { get; init; }
    public required Guid TemplateId { get; init; }
    public required string Name { get; init; }
    public required int TotalSessions { get; init; }

    /// <summary>Sessions still to use; null (a new sale) means all of them. Set by the import of old records.</summary>
    public int? RemainingSessions { get; init; }

    public required Money PricePerSession { get; init; }
    public required Money TotalPrice { get; init; }
    public required Guid AssignedBy { get; init; }
    public DateTime? ExpiresAt { get; init; }

    /// <summary>Free trial package (pt.trial_sessions): price 0, one per member.</summary>
    public bool IsTrial { get; init; }

    /// <summary>The desk said the money is still to come.</summary>
    public bool NotPaidYet { get; init; }
}
