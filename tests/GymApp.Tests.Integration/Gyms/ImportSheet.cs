using System.Net.Http.Headers;
using ClosedXML.Excel;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>An Excel file with the four sheets of the import template, filled in the way a gym does.</summary>
internal sealed class ImportSheet
{
    private readonly XLWorkbook _workbook = new();

    public ImportSheet()
    {
        foreach (var name in new[] { "Members", "Payments", "Sessions", "InBody" })
            _workbook.Worksheets.Add(name).Cell(1, 1).Value = "MemberNumber";
    }

    /// <summary>The days are a real date, or what somebody typed.</summary>
    public sealed record MemberRow(string Number, string FirstName, string Phone, string? Email = null)
    {
        public object? JoinedAt { get; init; }
        public object? Born { get; init; }
        public string? Gender { get; init; } = "Female";
    }

    /// <summary>A day is text here, because that is how gyms often type it.</summary>
    public sealed record PaymentRow(string Number, decimal Amount, string? PaidAt = null, string? Receipt = null);

    public sealed record SessionsRow(string Number, string? CoachPhone, int? Total, int? Remaining)
    {
        /// <summary>A real date, or what somebody typed.</summary>
        public object? SoldAt { get; init; }
    }

    public sealed record InBodyRow(string Number, DateTime MeasuredAt, double Weight);

    public ImportSheet Member(MemberRow m) =>
        Row("Members", m.Number, m.FirstName, "Adel", m.Email, m.Phone, m.Born, m.Gender, m.JoinedAt, "Ladies");

    public ImportSheet Payment(PaymentRow p) =>
        Row("Payments", p.Number, p.Amount, "EGP", "Cash", "Membership", p.Receipt, p.PaidAt);

    public ImportSheet Sessions(SessionsRow s) =>
        Row("Sessions", s.Number, s.CoachPhone, "10 private sessions", s.Total, s.Remaining, 5000, "EGP", s.SoldAt, null);

    public ImportSheet InBody(InBodyRow r) =>
        Row("InBody", r.Number, r.MeasuredAt, r.Weight, 24.5, "31.2");

    private ImportSheet Row(string sheet, params object?[] cells)
    {
        var worksheet = _workbook.Worksheet(sheet);
        var row = worksheet.LastRowUsed()!.RowNumber() + 1;
        for (var i = 0; i < cells.Length; i++)
            worksheet.Cell(row, i + 1).Value = XLCellValue.FromObject(cells[i]);
        return this;
    }

    public MultipartFormDataContent AsUpload(string source = "Excel")
    {
        using var file = new MemoryStream();
        _workbook.SaveAs(file);
        return Upload(file.ToArray(), source);
    }

    public static MultipartFormDataContent Upload(byte[] bytes, string source = "Excel")
    {
        var content = new ByteArrayContent(bytes);
        content.Headers.ContentType = new MediaTypeHeaderValue("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
        return new MultipartFormDataContent { { content, "file", "members.xlsx" }, { new StringContent(source), "source" } };
    }
}
