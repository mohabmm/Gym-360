using ClosedXML.Excel;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.IntegrationEvents;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

internal sealed class ExcelImportParser : IImportParser
{
    /// <summary>Starts the receipt number of a payment the gym wrote without one.</summary>
    internal const string ImportedReceiptPrefix = "IMP-";

    private static readonly string[] Sheets = ["Members", "Payments", "Sessions", "InBody"];

    public bool CanHandle(DataImportSource source) =>
        source is DataImportSource.Excel or DataImportSource.Odoo or DataImportSource.Daftra;

    public Task<ParsedImport> ParseAsync(Guid importJobId, Guid gymId, Stream content, CancellationToken cancellationToken = default)
    {
        var context = new ImportContext(importJobId, gymId);

        using var workbook = Open(content);
        if (!Sheets.Any(workbook.Worksheets.Contains))
            throw new InvalidDataException(
                $"This file has none of the sheets {string.Join(", ", Sheets)}. Copy your rows into the template, then upload it.");

        var members = ParseSheet(workbook, "Members", context, ParseMember);
        var payments = ParseSheet(workbook, "Payments", context, ParsePayment);
        var packages = ParseSheet(workbook, "Sessions", context, ParseSessionPackage);
        var inBody = ParseSheet(workbook, "InBody", context, ParseInBody);

        return Task.FromResult(new ParsedImport(members, payments, packages, inBody, context.Errors));
    }

    private static XLWorkbook Open(Stream content)
    {
        try
        {
            return new XLWorkbook(content);
        }
        catch (Exception ex)
        {
            throw new InvalidDataException("This is not an Excel file we can read. Save it from Excel as .xlsx, then upload it again.", ex);
        }
    }

    private static List<T> ParseSheet<T>(XLWorkbook workbook, string sheet, ImportContext context, Func<ImportRow, T?> parseRow)
        where T : class
    {
        var parsed = new List<T>();
        if (!workbook.TryGetWorksheet(sheet, out var ws)) return parsed;

        var used = ws.RangeUsed();
        if (used is null) return parsed;

        foreach (var cells in used.RowsUsed().Skip(1))
        {
            var row = new ImportRow(sheet, cells, context);
            try
            {
                var item = parseRow(row);
                if (item is not null) parsed.Add(item);
            }
            catch (Exception ex)
            {
                row.AddError("Row", ex.Message);
            }
        }

        return parsed;
    }

    private static DataImportMemberIntegrationEvent? ParseMember(ImportRow row)
    {
        var memberNumber = row.Cell(1).MemberNumber();
        var firstName = row.Cell(2).TrimmedString();
        var lastName = row.Cell(3).TrimmedString();
        var email = row.Cell(4).OptionalString();
        var phone = row.Cell(5).TrimmedString();
        var gender = row.Cell(7).TrimmedString();
        var section = row.Cell(9).OptionalString()?.KnownAs(ImportWords.Sections);

        if (string.IsNullOrWhiteSpace(memberNumber))
        { row.AddError("MemberNumber", "required"); return null; }
        if (string.IsNullOrWhiteSpace(firstName))
        { row.AddError("FirstName", "required"); return null; }
        if (string.IsNullOrWhiteSpace(phone))
        { row.AddError("Phone", "required"); return null; }

        // A day we can't read does not keep the member out, but the gym is told.
        var dob = row.Field(6, "DateOfBirth").DateOrReported("left empty");
        var joinedAt = row.Field(8, "JoinedAt").DateOrReported("today is used") ?? DateTime.UtcNow;
        var nationalId = ReadNationalId(row);

        return new DataImportMemberIntegrationEvent(
            row.Context.JobId, row.Number, row.Context.GymId, memberNumber, firstName, lastName,
            email, phone, dob, gender, joinedAt, section, nationalId);
    }

    // National ID is optional. If present it must be exactly 14 digits
    // (Egyptian NID). A malformed value is logged but does NOT block the
    // member row — the member imports with NationalId=null so staff can
    // fix the value later from the errors report.
    private static string? ReadNationalId(ImportRow row)
    {
        var nationalId = row.Cell(10).IdNumberOrNull();
        if (nationalId is null) return null;
        if (nationalId.Length == 14 && nationalId.All(char.IsDigit)) return nationalId;

        row.AddError("NationalId", $"invalid '{nationalId}' (must be 14 digits)");
        return null;
    }

    private static DataImportPaymentIntegrationEvent? ParsePayment(ImportRow row)
    {
        var memberNumber = row.Cell(1).MemberNumber();
        var amount = row.Field(2, "Amount").RequiredNumber();
        var currency = row.Cell(3).StringOr("EGP");
        var written = row.Cell(4).WrittenOrNull() ?? "Cash";
        var method = WrittenPaymentMethod.Read(written);
        var purpose = row.Cell(5).StringOr("MembershipRenewal");
        var receipt = row.Cell(6).OptionalString();
        var paidAt = row.Field(7, "PaidAt").OptionalDate();

        if (string.IsNullOrWhiteSpace(memberNumber))
        { row.AddError("MemberNumber", "required"); return null; }
        if (amount <= 0)
        { row.AddError("Amount", "must be > 0"); return null; }
        if (method is null)
        { row.AddError("PaymentMethod", $"'{written}' is not a way of paying we know: write Cash, Card, BankTransfer, Online"); return null; }

        return new DataImportPaymentIntegrationEvent(
            row.Context.JobId, row.Number, row.Context.GymId, memberNumber, amount,
            currency, method, purpose.KnownAs(ImportWords.Purposes),
            receipt ?? $"{ImportedReceiptPrefix}{RowFingerprint.Of(row.Context, memberNumber, (double)amount, currency, purpose, paidAt):N}",
            paidAt ?? DateTime.UtcNow);
    }

    private static DataImportSessionPackageIntegrationEvent? ParseSessionPackage(ImportRow row)
    {
        var memberNumber = row.Cell(1).MemberNumber();
        var trainerNumber = row.Cell(2).OptionalString();
        var name = row.Cell(3).StringOr("Imported Package");
        var total = (int)row.Field(4, "TotalSessions").RequiredNumber();
        var remaining = (int)row.Field(5, "RemainingSessions").RequiredNumber();
        var price = row.Field(6, "TotalPrice").RequiredNumber();
        var currency = row.Cell(7).StringOr("EGP");
        var purchasedAt = row.Field(8, "PurchasedAt").OptionalDate();
        var expiresAt = row.Field(9, "ExpiresAt").OptionalDate();

        if (string.IsNullOrWhiteSpace(memberNumber))
        { row.AddError("MemberNumber", "required"); return null; }
        if (total <= 0)
        { row.AddError("TotalSessions", "must be > 0"); return null; }

        return new DataImportSessionPackageIntegrationEvent(
            row.Context.JobId, row.Number, row.Context.GymId, memberNumber, trainerNumber,
            name, total, Math.Clamp(remaining, 0, total),
            price, currency, purchasedAt ?? DateTime.UtcNow, expiresAt,
            RowFingerprint.Of(row.Context, memberNumber, trainerNumber, name, total, price, purchasedAt, expiresAt));
    }

    private static DataImportInBodyIntegrationEvent? ParseInBody(ImportRow row)
    {
        var memberNumber = row.Cell(1).MemberNumber();
        var measuredAt = row.Field(2, "MeasuredAt").OptionalDate() ?? DateTime.UtcNow;
        var notes = row.Cell(10).OptionalString();

        if (string.IsNullOrWhiteSpace(memberNumber))
        { row.AddError("MemberNumber", "required"); return null; }

        return new DataImportInBodyIntegrationEvent(
            row.Context.JobId, row.Number, row.Context.GymId, memberNumber, measuredAt,
            WeightKg: row.Field(3, "WeightKg").NumberOrReported(),
            BodyFatPercentage: row.Field(4, "BodyFatPercentage").NumberOrReported(),
            SkeletalMuscleMassKg: row.Field(5, "SkeletalMuscleMassKg").NumberOrReported(),
            VisceralFatLevel: row.Field(6, "VisceralFatLevel").NumberOrReported(),
            Bmi: row.Field(7, "Bmi").NumberOrReported(),
            BasalMetabolicRate: row.Field(8, "BasalMetabolicRate").NumberOrReported(),
            BodyWaterKg: row.Field(9, "BodyWaterKg").NumberOrReported(),
            notes);
    }
}
