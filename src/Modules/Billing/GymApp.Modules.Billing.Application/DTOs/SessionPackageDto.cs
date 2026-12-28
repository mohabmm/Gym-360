namespace GymApp.Modules.Billing.Application.DTOs;

public sealed record SessionPackageDto
{
    public Guid Id { get; init; }
    public Guid GymId { get; init; }
    public Guid TrainerId { get; init; }
    public Guid MemberId { get; init; }
    public Guid TemplateId { get; init; }
    public required string Name { get; init; }
    public int TotalSessions { get; init; }
    public int RemainingSessions { get; init; }
    public decimal PricePerSession { get; init; }
    public decimal TotalPrice { get; init; }
    public required string Currency { get; init; }
    public required string Status { get; init; }
    public DateTime? ExpiresAt { get; init; }
    public required List<PackageUsageDto> UsageHistory { get; init; }
    public Guid AssignedBy { get; init; }
    public DateTime CreatedAt { get; init; }
    public bool IsTrial { get; init; }
    public string? MemberName { get; init; }
    public string? TrainerName { get; init; }

    /// <summary>When its last session was used; null while it runs, and for the ones that finished before this was written down.</summary>
    public DateTime? FinishedAt { get; init; }

    /// <summary>What was paid of <see cref="TotalPrice"/>. Null for a coach, who is not told.</summary>
    public decimal? PaidAmount { get; init; }

    /// <summary>
    /// Free, Paid, PartPaid, NotPaid, or NotRecorded when nobody wrote anything about its money (which
    /// is not a debt). Null for a coach.
    /// </summary>
    public string? MoneyState { get; init; }

    /// <summary>
    /// The coach is no longer in the gym: the sessions left go to the next coach the desk picks. Only
    /// said when one member's packages are asked for.
    /// </summary>
    public bool CoachLeft { get; init; }

    /// <summary>The member was removed from the gym and still owes. Only in a list asked for with those who left.</summary>
    public bool MemberLeft { get; init; }
}
