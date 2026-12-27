namespace GymApp.Modules.Billing.Shared;

/// <summary>
/// Asks Billing, before a data import delivers its rows, which of the sheet's payments and packages it
/// already has: a sheet uploaded twice must not double a gym's money. Implementation lives in the
/// Billing module infrastructure.
/// </summary>
public interface IImportedMoneyCheck
{
    /// <summary>The payments that already use one of these receipt numbers.</summary>
    Task<IReadOnlyList<RecordedPayment>> PaymentsWithReceiptsAsync(
        IReadOnlyCollection<string> receiptNumbers, CancellationToken cancellationToken = default);

    /// <summary>Which of these packages are already there.</summary>
    Task<IReadOnlyCollection<Guid>> KnownPackagesAsync(
        IReadOnlyCollection<Guid> packageIds, CancellationToken cancellationToken = default);
}

public sealed record RecordedPayment(string ReceiptNumber, decimal Amount, DateTime? PaidAt);
