using System.Globalization;
using System.Text.RegularExpressions;
using ClosedXML.Excel;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

/// <summary>Tolerant readers for the loosely-typed cells of an import workbook.</summary>
internal static class ExcelCellReader
{
    public static string TrimmedString(this IXLCell cell) => cell.GetString().Trim();

    public static string? OptionalString(this IXLCell cell)
    {
        var value = cell.GetString();
        return string.IsNullOrWhiteSpace(value) ? null : value.Trim();
    }

    public static string StringOr(this IXLCell cell, string fallback) => cell.OptionalString() ?? fallback;

    // Dates typed as text are read the Egyptian way, day first: "05/12/2026" is 5 December. The
    // invariant culture alone read it as 12 May, and could not read "25/12/2026" at all.
    private static readonly string[] DayFirstFormats =
    {
        "d/M/yyyy", "d-M-yyyy", "d.M.yyyy", "d/M/yyyy H:mm", "d-M-yyyy H:mm", "d/M/yyyy H:mm:ss",
        "d/M/yy", "d-M-yy", "d.M.yy", "d/M/yyyy h:mm tt", "d/M/yyyy h:mm:ss tt"
    };

    public static DateTime? DateTimeOrNull(this IXLCell cell)
    {
        if (cell.IsEmpty()) return null;
        if (cell.DataType == XLDataType.DateTime) return cell.GetDateTime();

        var text = WesternDigits(cell.GetString());
        if (DateTime.TryParseExact(text, DayFirstFormats, CultureInfo.InvariantCulture, DateTimeStyles.AssumeLocal, out var dayFirst))
            return dayFirst;
        return DateTime.TryParse(text, CultureInfo.InvariantCulture, DateTimeStyles.AssumeLocal, out var d) ? d : null;
    }

    public static decimal? DecimalOrNull(this IXLCell cell)
    {
        if (cell.IsEmpty()) return null;
        if (cell.DataType == XLDataType.Number) return (decimal)cell.GetDouble();
        return ReadDecimal(WesternDigits(cell.GetString()));
    }

    /// <summary>A number that may carry its currency: "500 جنيه", "EGP 1,500", "٧٥٠٫٥".</summary>
    public static decimal? MoneyOrNull(this IXLCell cell) =>
        cell.DecimalOrNull() ?? ReadDecimal(WithoutCurrency(WesternDigits(cell.GetString())));

    private static decimal? ReadDecimal(string text) =>
        decimal.TryParse(DecimalComma.Replace(text, "$1.$2"), NumberStyles.Any, CultureInfo.InvariantCulture, out var d) ? d : null;

    private static readonly string[] Currencies = ["ج.م.", "ج.م", "جنيها", "جنيه", "EGP", "LE", "L.E."];

    private static string WithoutCurrency(string text)
    {
        var currency = Currencies.FirstOrDefault(c =>
            text.EndsWith(c, StringComparison.OrdinalIgnoreCase) || text.StartsWith(c, StringComparison.OrdinalIgnoreCase));
        return currency is null ? text : text.Replace(currency, string.Empty, StringComparison.OrdinalIgnoreCase).Trim();
    }

    // "68,5" is 68.5 kilos, not 685. A comma before three digits stays what it is in "1,200".
    private static readonly Regex DecimalComma = new(@"^(-?\d+),(\d{1,2}|\d{4,})$");

    // National IDs are long digit strings. When a user types one into Excel it is
    // often stored as a NUMBER, and GetString() then yields scientific notation
    // ("1.23457E+13"). Read numeric cells as a 0-decimal integer so the 14 digits
    // survive intact; otherwise fall back to the trimmed string.
    public static string? IdNumberOrNull(this IXLCell cell)
    {
        if (cell.IsEmpty()) return null;
        if (cell.DataType == XLDataType.Number)
            return ((long)Math.Round(cell.GetDouble())).ToString(CultureInfo.InvariantCulture);
        return cell.OptionalString() is { } typed ? WesternDigits(typed) : null;
    }

    /// <summary>A member's number: «٧٨٢٤» and "7824" are one member.</summary>
    public static string MemberNumber(this IXLCell cell) => WesternDigits(cell.GetString());

    /// <summary>What somebody typed in the cell; a lone dash is how many people leave a cell empty.</summary>
    public static string? WrittenOrNull(this IXLCell cell) =>
        cell.OptionalString() is { } text && text.Trim('-', '–', '—', ' ').Length > 0 ? text : null;

    // Arabic keyboards type «٦٨٫٥» and «١٬٢٠٠»; right-to-left sheets also carry invisible direction marks.
    private static string WesternDigits(string text) =>
        string.Concat(text.Where(c => !char.IsControl(c) && char.GetUnicodeCategory(c) != UnicodeCategory.Format).Select(Western)).Trim();

    private static char Western(char c) => c switch
    {
        '٫' => '.',
        '٬' or '،' => ',',
        _ when char.IsDigit(c) => (char)('0' + (int)char.GetNumericValue(c)),
        _ => c,
    };
}
