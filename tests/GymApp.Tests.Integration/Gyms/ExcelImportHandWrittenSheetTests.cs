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

    private static Task<ParsedImport> PaymentAsync(PaymentRow row) =>
        ParseAsync("Payments", "12", row.Amount, null, row.Method, row.Purpose);

    /// <summary>What a gym wrote in one cell, and what it means.</summary>
    public sealed record Cell(string? Written, object? Means = null);

    private sealed record PaymentRow(object? Amount)
    {
        public string? Method { get; init; }
        public string? Purpose { get; init; }

        public static PaymentRow PaidBy(Cell way) => new(500) { Method = way.Written };
    }

    public static TheoryData<Cell> WaysToPay => new()
    {
        new("كاش", "Cash"), new("نقدي", "Cash"), new("نقدًا", "Cash"), new("Cash", "Cash"), new("فيزا", "Card"),
        new("Visa", "Card"), new("card", "Card"), new("credit card", "Card"), new("Debit Card", "Card"),
        new("MasterCard", "Card"), new("بطاقة", "Card"), new("بطاقة بنكية", "Card"), new("كارت", "Card"),
        new("كريدت", "Card"), new("تحويل بنكي", "BankTransfer"), new("bank transfer", "BankTransfer"),
        new("transfer", "BankTransfer"), new("BankTransfer", "BankTransfer"), new("بنك", "BankTransfer"),
        new("online", "Online"), new("اونلاين", "Online"), new("أونلاين", "Online"), new(null, "Cash"),
        new("-", "Cash"),
    };

    [Theory]
    [MemberData(nameof(WaysToPay))]
    public async Task How_it_was_paid_is_read_in_the_words_the_gym_uses(Cell cell) =>
        (await PaymentAsync(PaymentRow.PaidBy(cell))).Payments.Single().PaymentMethod.Should().Be((string)cell.Means!);

    public static TheoryData<Cell> PhoneWallets => new()
    {
        new("wallet"), new("محفظة"), new("محفظة إلكترونية"), new("Vodafone Cash"), new("فودافون كاش"),
        new("Orange Cash"), new("اتصالات كاش"), new("انستاباي"), new("InstaPay"), new("تحويل على انستا باي"),
    };

    // Money on a phone wallet is not in the drawer, though its name says "cash". The desk records InstaPay with the wallets too.
    [Theory]
    [MemberData(nameof(PhoneWallets))]
    public async Task Money_paid_from_a_phone_wallet_is_not_counted_as_cash(Cell cell) =>
        (await PaymentAsync(PaymentRow.PaidBy(cell))).Payments.Single().PaymentMethod.Should().Be("Online");

    public static TheoryData<Cell> UnknownWaysToPay => new()
    {
        new("شيك"), new("99"), new("?"),
    };

    // "فيزا" and anything else the server did not know used to be counted as cash in the drawer.
    [Theory]
    [MemberData(nameof(UnknownWaysToPay))]
    public async Task A_way_of_paying_nobody_knows_is_reported_and_not_called_cash(Cell cell)
    {
        var parsed = await PaymentAsync(PaymentRow.PaidBy(cell));

        parsed.Payments.Should().BeEmpty();
        parsed.Errors.Single().Should().BeEquivalentTo(new { Sheet = "Payments", RowNumber = 2, Column = "PaymentMethod" });
        parsed.Errors.Single().Message.Should().Contain(cell.Written!).And.Contain("Cash, Card, BankTransfer, Online");
    }

    public static TheoryData<Cell> AmountsOfMoney => new()
    {
        new("500 جنيه", 500m), new("1,500 ج.م", 1500m), new("٧٥٠٫٥", 750.5m), new("٢٬٠٠٠", 2000m),
        new("EGP 300", 300m),
    };

    [Theory]
    [MemberData(nameof(AmountsOfMoney))]
    public async Task Money_written_with_its_currency_or_in_Arabic_digits_is_read(Cell cell)
    {
        (await PaymentAsync(new(cell.Written))).Payments.Single().Amount.Should().Be((decimal)cell.Means!);
    }

    public static TheoryData<Cell> NotAmounts => new()
    {
        new("خمسمية"), new("500+200"), new(null),
    };

    [Theory]
    [MemberData(nameof(NotAmounts))]
    public async Task An_amount_that_is_not_a_number_says_which_cell_and_what_is_in_it(Cell cell)
    {
        var parsed = await PaymentAsync(new(cell.Written));

        parsed.Payments.Should().BeEmpty();
        parsed.Errors.Single().Message.Should().Be($"Amount '{cell.Written}' is not a number");
    }

    public static TheoryData<Cell> WhatFor => new()
    {
        new("باقة", "SessionPackage"), new("برايفت", "SessionPackage"), new("منتج", "Product"),
        new("اشتراك", "Membership"), new("Product", "Product"),
    };

    [Theory]
    [MemberData(nameof(WhatFor))]
    public async Task What_was_paid_for_is_read_in_Arabic_too(Cell cell)
    {
        (await PaymentAsync(new(500) { Method = "Cash", Purpose = cell.Written })).Payments.Single().Purpose.Should().Be((string)cell.Means!);
    }

    public static TheoryData<Cell> Sections => new()
    {
        new("سيدات", "Womens"), new("حريمي", "Womens"), new("Ladies", "Womens"), new("رجال", "Mens"),
        new("مختلط", "Mixed"), new("Studio B", "Studio B"),
    };

    [Theory]
    [MemberData(nameof(Sections))]
    public async Task The_members_section_is_read_in_Arabic(Cell cell) =>
        (await ParseAsync("Members", "12", "سارة", "علي", null, "01012345678", null, "أنثى", null, cell.Written))
            .Members.Single().Section.Should().Be((string)cell.Means!);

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
