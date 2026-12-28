namespace GymApp.Modules.Billing.Application.DTOs;

public sealed record SessionPackageDto(
    Guid Id,
    Guid GymId,
    Guid TrainerId,
    Guid MemberId,
    Guid TemplateId,
    string Name,
    int TotalSessions,
    int RemainingSessions,
    decimal PricePerSession,
    decimal TotalPrice,
    string Currency,
    string Status,
    DateTime? ExpiresAt,
    List<PackageUsageDto> UsageHistory,
    Guid AssignedBy,
    DateTime CreatedAt,
    bool IsTrial = false,
    string? MemberName = null,
    string? TrainerName = null)
{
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
}
