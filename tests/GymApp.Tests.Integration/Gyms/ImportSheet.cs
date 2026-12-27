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

    public ImportSheet Member(string number, string firstName, string phone, string? email = null, object? joinedAt = null) =>
        Row("Members", number, firstName, "Adel", email, phone, null, "Female", joinedAt, "Ladies");

    public ImportSheet Payment(string number, object amount, object? paidAt = null) =>
        Row("Payments", number, amount, "EGP", "Cash", "Membership", null, paidAt);

    public ImportSheet Sessions(string number, string? coachPhone, int total, int remaining) =>
        Row("Sessions", number, coachPhone, "10 private sessions", total, remaining, 5000, "EGP", null, null);

    public ImportSheet InBody(string number, object measuredAt, object weight) =>
        Row("InBody", number, measuredAt, weight, 24.5, "31.2");

    public ImportSheet Row(string sheet, params object?[] cells)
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
