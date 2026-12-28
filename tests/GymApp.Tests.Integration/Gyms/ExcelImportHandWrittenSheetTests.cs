using ClosedXML.Excel;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Infrastructure.Services;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>Sheets as Egyptian gyms fill them in: Arabic words, "500 جنيه", and files of their own.</summary>
public sealed class ExcelImportHandWrittenSheetTests
{
    private static async Task<ParsedImport> ParseAsync(string sheet, params object?[] cells)
    {
        using var workbook = new XLWorkbook();
        var worksheet = workbook.Worksheets.Add(sheet);
        worksheet.Cell(1, 1).Value = "MemberNumber";
        for (var i = 0; i < cells.Length; i++)
            worksheet.Cell(2, i + 1).Value = XLCellValue.FromObject(cells[i]);
        var file = new MemoryStream();
        workbook.SaveAs(file);
        file.Position = 0;
        return await new ExcelImportParser().ParseAsync(Guid.NewGuid(), Guid.NewGuid(), file);
    }

    private static Task<ParsedImport> PaymentAsync(object? amount, string? method = null, string? purpose = null) =>
        ParseAsync("Payments", "12", amount, null, method, purpose);

    private static Task<ParsedImport> MemberAsync(string gender, string section) =>
        ParseAsync("Members", "12", "سارة", "علي", null, "01012345678", null, gender, null, section);

    [Theory]
    [InlineData("كاش", "Cash")]
    [InlineData("نقدي", "Cash")]
    [InlineData("فيزا", "Card")]
    [InlineData("Visa", "Card")]
    [InlineData("تحويل بنكي", "BankTransfer")]
    [InlineData("bank transfer", "BankTransfer")]
    [InlineData("انستاباي", "Online")]
    [InlineData("فودافون كاش", "Online")]
    [InlineData("online", "Online")]
    [InlineData(null, "Cash")]
    public async Task How_it_was_paid_is_read_in_the_words_the_gym_uses(string? written, string method)
    {
        (await PaymentAsync(500, written)).Payments.Single().PaymentMethod.Should().Be(method);
    }

    // "فيزا" and anything else the server did not know used to be counted as cash in the drawer.
    [Fact]
    public async Task A_way_of_paying_nobody_knows_is_reported_and_not_called_cash()
    {
        var parsed = await PaymentAsync(500, "شيك");

        parsed.Payments.Should().BeEmpty();
        parsed.Errors.Single().Should().BeEquivalentTo(new { Sheet = "Payments", RowNumber = 2, Column = "PaymentMethod" });
        parsed.Errors.Single().Message.Should().Contain("شيك").And.Contain("Cash, Card, BankTransfer, Online");
    }

    [Theory]
    [InlineData("500 جنيه", 500)]
    [InlineData("1,500 ج.م", 1500)]
    [InlineData("٧٥٠٫٥", 750.5)]
    [InlineData("٢٬٠٠٠", 2000)]
    [InlineData("EGP 300", 300)]
    public async Task Money_written_with_its_currency_or_in_Arabic_digits_is_read(string written, decimal amount)
    {
        (await PaymentAsync(written)).Payments.Single().Amount.Should().Be(amount);
    }

    [Theory]
    [InlineData("خمسمية")]
    [InlineData("500+200")]
    [InlineData(null)]
    public async Task An_amount_that_is_not_a_number_says_which_cell_and_what_is_in_it(string? written)
    {
        var parsed = await PaymentAsync(written);

        parsed.Payments.Should().BeEmpty();
        parsed.Errors.Single().Message.Should().Be($"Amount '{written}' is not a number");
    }

    [Theory]
    [InlineData("باقة", "SessionPackage")]
    [InlineData("برايفت", "SessionPackage")]
    [InlineData("منتج", "Product")]
    [InlineData("اشتراك", "Membership")]
    [InlineData("Product", "Product")]
    public async Task What_was_paid_for_is_read_in_Arabic_too(string written, string purpose)
    {
        (await PaymentAsync(500, "Cash", written)).Payments.Single().Purpose.Should().Be(purpose);
    }

    // A woman written as "أنثى" came in as a man, and her diet numbers with it.
    [Theory]
    [InlineData("أنثى", "سيدات", "Female", "Womens")]
    [InlineData("انثي", "حريمي", "Female", "Womens")]
    [InlineData("ذكر", "رجال", "Male", "Mens")]
    [InlineData("Female", "Ladies", "Female", "Womens")]
    [InlineData("Male", "مختلط", "Male", "Mixed")]
    [InlineData("male", "Studio B", "male", "Studio B")]
    public async Task Who_the_member_is_and_their_section_are_read_in_Arabic(string gender, string section, string readGender, string readSection)
    {
        var member = (await MemberAsync(gender, section)).Members.Single();

        (member.Gender, member.Section).Should().Be((readGender, readSection));
    }

    // It said "Completed" with nothing in it, and the owner thought the members were there.
    [Fact]
    public async Task A_file_with_none_of_our_sheets_is_refused_with_what_to_do()
    {
        await FluentActions.Awaiting(() => ParseAsync("ورقة1", "12", "سارة"))
            .Should().ThrowAsync<InvalidDataException>().WithMessage("*Members, Payments, Sessions, InBody*template*");
    }

    [Fact]
    public async Task A_file_that_is_not_Excel_says_so_in_plain_words()
    {
        await FluentActions.Awaiting(() => new ExcelImportParser().ParseAsync(Guid.NewGuid(), Guid.NewGuid(), new MemoryStream("not excel"u8.ToArray())))
            .Should().ThrowAsync<InvalidDataException>().WithMessage("*not an Excel file*.xlsx*");
    }
}
