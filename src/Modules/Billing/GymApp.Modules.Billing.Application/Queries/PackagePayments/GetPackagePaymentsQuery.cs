using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Billing.Application.Queries.PackagePayments;

/// <summary>Everything written down about one package's money, newest first, cancelled payments included.</summary>
public sealed record GetPackagePaymentsQuery(Guid GymId, Guid PackageId) : IQuery<IReadOnlyList<PackagePaymentDto>>;

public sealed record PackagePaymentDto
{
    public required Guid Id { get; init; }
    public required decimal Amount { get; init; }
    public required string Currency { get; init; }
    public required string PaymentMethod { get; init; }

    /// <summary>Completed, or Voided for one that was written down wrongly.</summary>
    public required string Status { get; init; }

    /// <summary>Money the gym gave back: <see cref="Amount"/> is then below zero.</summary>
    public bool IsGivenBack { get; init; }

    public DateTime? PaidAt { get; init; }
    public string? RecordedByName { get; init; }
    public string? VoidReason { get; init; }
    public DateTime? VoidedAt { get; init; }
    public string? VoidedByName { get; init; }
}
