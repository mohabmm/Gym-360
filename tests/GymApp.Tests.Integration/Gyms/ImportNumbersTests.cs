using ClosedXML.Excel;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Infrastructure.Services;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>
/// Numbers and days a gym typed as text in its sheet: weights with a comma, prices with thousands,
/// Arabic digits; and what the gym is told when one of them can't be read.
/// </summary>
public class ImportNumbersTests
{
    [Theory]
    [InlineData("68,5", 68.5)]
    [InlineData("68.5", 68.5)]
    [InlineData("70", 70)]
    [InlineData("٦٨٫٥", 68.5)]
    [InlineData("٦٨،٥", 68.5)]
    [InlineData("٧٠", 70)]
    public async Task A_weight_typed_with_a_comma_is_not_ten_times_heavier(string typed, double kilos)
    {
        var sheet = await ReadAsync("InBody", "M001", new DateTime(2026, 12, 1), typed);

        sheet.InBodyRecords.Should().ContainSingle().Which.WeightKg.Should().Be((decimal)kilos);
    }

    [Theory]
    [InlineData("1,200", 1200)]
    [InlineData("1,200.50", 1200.5)]
    [InlineData("850,5", 850.5)]
    [InlineData("١٢٠٠", 1200)]
    [InlineData("١٬٢٠٠", 1200)]
    [InlineData("١٬٢٠٠٫٥٠", 1200.5)]
    public async Task A_payment_typed_with_a_comma_keeps_its_amount(string typed, double pounds)
    {
        var sheet = await ReadAsync("Payments", "M001", typed, "EGP", "Cash");

        sheet.Payments.Should().ContainSingle().Which.Amount.Should().Be((decimal)pounds);
    }

    [Theory]
    [InlineData("٠٥/١٢/٢٠٢٦")]
    [InlineData("٥-١٢-٢٠٢٦")]
    [InlineData("05/12/2026")]
    [InlineData("5/12/26")]
    [InlineData("05/12/2026 6:30 PM")]
    public async Task A_day_typed_in_Egypt_is_read_day_first_in_either_digits(string typed)
    {
        var sheet = await ReadAsync("Payments", "M001", 300, "EGP", "Cash", "Membership", "R-1", typed);

        sheet.Errors.Should().BeEmpty();
        sheet.Payments.Should().ContainSingle().Which.PaidAt.Date.Should().Be(new DateTime(2026, 12, 5));
    }

    // The kiosk and the money rows look the member up by "7824".
    [Fact]
    public async Task A_member_number_and_national_id_in_Arabic_digits_are_the_same_numbers()
    {
        var sheet = await ReadAsync("Members", "٧٨٢٤", "Sara", "Adel", "", "01000000123", "", "", "", "", "٢٩٠٠١٠١١٢٣٤٥٦٧");

        sheet.Errors.Should().BeEmpty();
        var member = sheet.Members.Should().ContainSingle().Subject;
        (member.MemberNumber, member.NationalId).Should().Be(("7824", "29001011234567"));
    }

    // "Since last summer" passed for "joined today" without a word, and a birth day that could not be read disappeared.
    [Fact]
    public async Task A_member_whose_days_cannot_be_read_is_imported_and_the_gym_is_told()
    {
        var sheet = await ReadAsync("Members", "7824", "Sara", "Adel", "", "01000000123", "20 مايو", "Female", "since last summer");

        var member = sheet.Members.Should().ContainSingle().Subject;
        member.DateOfBirth.Should().BeNull();
        member.JoinedAt.Should().BeCloseTo(DateTime.UtcNow, TimeSpan.FromMinutes(1));
        sheet.Errors.Select(e => (e.RowNumber, e.Column)).Should().BeEquivalentTo(new[] { (2, "DateOfBirth"), (2, "JoinedAt") });
        sheet.Errors.Should().Contain(e => e.Message.Contains("since last summer"));
    }

    [Fact]
    public async Task An_InBody_number_that_cannot_be_read_is_in_the_error_file_and_the_rest_of_the_scan_arrives()
    {
        var sheet = await ReadAsync("InBody", "7824", new DateTime(2026, 12, 1), 68.5, "about 24", 31.2, 7, 22, "١٥٠٠", "4O");

        var scan = sheet.InBodyRecords.Should().ContainSingle().Subject;
        (scan.WeightKg, scan.BodyFatPercentage, scan.SkeletalMuscleMassKg, scan.BasalMetabolicRate, scan.BodyWaterKg)
            .Should().Be((68.5m, null, 31.2m, 1500m, null));
        sheet.Errors.Select(e => (e.RowNumber, e.Column)).Should().BeEquivalentTo(new[] { (2, "BodyFatPercentage"), (2, "BodyWaterKg") });
        sheet.Errors.Should().Contain(e => e.Message.Contains("about 24"));
    }

    [Fact]
    public async Task Empty_cells_and_dashes_are_no_mistake()
    {
        var members = await ReadAsync("Members", "7824", "Sara", "Adel", "", "01000000123", "-", "", " ");
        var scans = await ReadAsync("InBody", "7824", new DateTime(2026, 12, 1), 68.5, "", "-", "—");

        members.Members.Should().ContainSingle();
        scans.InBodyRecords.Should().ContainSingle();
        members.Errors.Concat(scans.Errors).Should().BeEmpty();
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
