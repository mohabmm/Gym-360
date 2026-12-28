using ClosedXML.Excel;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Infrastructure.Services;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>Numbers a gym typed as text in its sheet: weights with a comma, prices with thousands.</summary>
public class ImportNumbersTests
{
    [Theory]
    [InlineData("68,5", 68.5)]
    [InlineData("68.5", 68.5)]
    [InlineData("70", 70)]
    public async Task A_weight_typed_with_a_comma_is_not_ten_times_heavier(string typed, double kilos)
    {
        var sheet = await ReadAsync("InBody", "M001", new DateTime(2026, 12, 1), typed);

        sheet.InBodyRecords.Should().ContainSingle().Which.WeightKg.Should().Be((decimal)kilos);
    }

    [Theory]
    [InlineData("1,200", 1200)]
    [InlineData("1,200.50", 1200.5)]
    [InlineData("850,5", 850.5)]
    public async Task A_payment_typed_with_a_comma_keeps_its_amount(string typed, double pounds)
    {
        var sheet = await ReadAsync("Payments", "M001", typed, "EGP", "Cash");

        sheet.Payments.Should().ContainSingle().Which.Amount.Should().Be((decimal)pounds);
    }

    private static async Task<ParsedImport> ReadAsync(string name, params XLCellValue[] cells)
    {
        using var workbook = new XLWorkbook();
        var sheet = workbook.Worksheets.Add(name);
        sheet.Cell(1, 1).Value = "MemberNumber";
        for (var i = 0; i < cells.Length; i++)
            sheet.Cell(2, i + 1).Value = cells[i];
        using var file = new MemoryStream();
        workbook.SaveAs(file);
        file.Position = 0;
        return await new ExcelImportParser().ParseAsync(Guid.NewGuid(), Guid.NewGuid(), file);
    }
}
