using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Infrastructure.Services;
using GymApp.Modules.Gyms.IntegrationEvents;

namespace GymApp.Modules.Gyms.Infrastructure.Jobs;

/// <summary>
/// Sets aside the payments and packages the gym already has. A gym that corrects a few rows often
/// uploads the whole sheet again, which used to double its money and its members' sessions. A receipt
/// number belongs to one payment only, so a repeated one is reported here: later it would only be lost.
/// </summary>
internal sealed class ImportedMoneyRows
{
    private const string PaymentsSheet = "Payments";
    private const string AlreadyImported = "already imported: this row is in the gym from an earlier upload";
    private const int MaxReceiptLength = 50;

    private readonly IImportedMoneyCheck _money;

    public ImportedMoneyRows(IImportedMoneyCheck money)
    {
        _money = money;
    }

    public async Task<List<DataImportPaymentIntegrationEvent>> NewPaymentsAsync(
        List<DataImportPaymentIntegrationEvent> rows, List<ImportRowError> errors, CancellationToken ct)
    {
        var recorded = (await _money.PaymentsWithReceiptsAsync(rows.Select(r => r.ReceiptNumber).ToList(), ct))
            .ToDictionary(p => p.ReceiptNumber, StringComparer.OrdinalIgnoreCase);
        var usable = new Dictionary<string, DataImportPaymentIntegrationEvent>(StringComparer.OrdinalIgnoreCase);

        foreach (var row in rows)
        {
            var problem = ProblemWith(row, recorded.GetValueOrDefault(row.ReceiptNumber))
                          ?? RepeatOf(row, usable.GetValueOrDefault(row.ReceiptNumber));
            if (problem is null)
                usable.Add(row.ReceiptNumber, row);
            else
                errors.Add(new ImportRowError(PaymentsSheet, row.RowNumber, "ReceiptNumber", problem));
        }

        return usable.Values.ToList();
    }

    private static string? ProblemWith(DataImportPaymentIntegrationEvent row, RecordedPayment? recorded)
    {
        if (row.ReceiptNumber.Length > MaxReceiptLength)
            return $"a receipt number has at most {MaxReceiptLength} letters and digits";
        if (recorded is null)
            return null;
        return HasNoReceipt(row) || IsSamePayment(row, recorded)
            ? AlreadyImported
            : $"receipt number '{row.ReceiptNumber}' already belongs to another payment in the gym";
    }

    private static bool IsSamePayment(DataImportPaymentIntegrationEvent row, RecordedPayment recorded) =>
        recorded.Amount == row.Amount && recorded.PaidAt?.Date == row.PaidAt.Date;

    private static string? RepeatOf(DataImportPaymentIntegrationEvent row, DataImportPaymentIntegrationEvent? first)
    {
        if (first is null)
            return null;
        return HasNoReceipt(row)
            ? $"the same as row {first.RowNumber}: if it is another payment, write its day or its receipt number"
            : $"receipt number '{row.ReceiptNumber}' is already on row {first.RowNumber}";
    }

    private static bool HasNoReceipt(DataImportPaymentIntegrationEvent row) =>
        row.ReceiptNumber.StartsWith(ExcelImportParser.ImportedReceiptPrefix, StringComparison.Ordinal);

    public async Task<List<DataImportSessionPackageIntegrationEvent>> NewPackagesAsync(
        List<DataImportSessionPackageIntegrationEvent> rows, List<ImportRowError> errors, CancellationToken ct)
    {
        var known = (await _money.KnownPackagesAsync(rows.Select(r => r.PackageId!.Value).ToList(), ct)).ToHashSet();
        var usable = new Dictionary<Guid, DataImportSessionPackageIntegrationEvent>();

        foreach (var row in rows)
        {
            var id = row.PackageId!.Value;
            if (known.Contains(id))
                errors.Add(new ImportRowError("Sessions", row.RowNumber, "PackageName", AlreadyImported));
            else if (usable.TryGetValue(id, out var first))
                errors.Add(new ImportRowError("Sessions", row.RowNumber, "PackageName",
                    $"the same as row {first.RowNumber}: if it is another package, write the day it was sold"));
            else
                usable.Add(id, row);
        }

        return usable.Values.ToList();
    }
}
