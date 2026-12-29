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

    /// <summary>Sessions the desk cancelled because the package was sold by mistake; the ones taken stay counted.</summary>
    public int CancelledSessions { get; init; }
    public DateTime? CancelledAt { get; init; }

    /// <summary>Who cancelled what was left and why. Null for a coach.</summary>
    public string? CancelledByName { get; init; }
    public string? CancelReason { get; init; }

    /// <summary>What the member was handed back; <see cref="PaidAmount"/> is already without it. Null for a coach.</summary>
    public decimal? GivenBackAmount { get; init; }

    /// <summary>
    /// What the gym gave back on top of the sessions nobody took, of a cancelled package: its own good will.
    /// <see cref="AmountDue"/> is already without it. Null for a coach.
    /// </summary>
    public decimal? ForgivenAmount { get; init; }

    /// <summary>
    /// What the member pays for it in the end: its price or, once cancelled, the value of the sessions taken
    /// less what the gym let go. Null for a coach.
    /// </summary>
    public decimal? AmountDue { get; init; }

    /// <summary>The value of the sessions taken so far at this package's price per session. Null for a coach.</summary>
    public decimal? TakenValue { get; init; }

    /// <summary>The price it was first sold for, once the desk put it right, with who did it and why. Null for a coach.</summary>
    public decimal? PriceBefore { get; init; }
    public string? PriceCorrectedByName { get; init; }
    public string? PriceCorrectionReason { get; init; }
    public DateTime? PriceCorrectedAt { get; init; }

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
