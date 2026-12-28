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
        "d/M/yyyy", "d-M-yyyy", "d.M.yyyy", "d/M/yyyy H:mm", "d-M-yyyy H:mm", "d/M/yyyy H:mm:ss"
    };

    public static DateTime? DateTimeOrNull(this IXLCell cell)
    {
        if (cell.IsEmpty()) return null;
        if (cell.DataType == XLDataType.DateTime) return cell.GetDateTime();

        var text = cell.GetString().Trim();
        if (DateTime.TryParseExact(text, DayFirstFormats, CultureInfo.InvariantCulture, DateTimeStyles.AssumeLocal, out var dayFirst))
            return dayFirst;
        return DateTime.TryParse(text, CultureInfo.InvariantCulture, DateTimeStyles.AssumeLocal, out var d) ? d : null;
    }

    /// <summary>The date of an optional cell; an unreadable one refuses the row instead of passing for today.</summary>
    public static DateTime? OptionalDate(this ImportRow row, int column, string name)
    {
        var cell = row.Cell(column);
        var date = cell.DateTimeOrNull();
        return date is null && cell.OptionalString() is { } text
            ? throw new FormatException($"{name} '{text}' is not a date")
            : date;
    }

    /// <summary>The number of a cell that must have one; the gym reads which cell it is, not "cast is not valid".</summary>
    public static double RequiredNumber(this ImportRow row, int column, string name) =>
        row.Cell(column).DecimalOrNull() is { } number
            ? (double)number
            : throw new FormatException($"{name} '{row.Cell(column).OptionalString()}' is not a number");

    public static decimal? DecimalOrNull(this IXLCell cell)
    {
        if (cell.IsEmpty()) return null;
        if (cell.DataType == XLDataType.Number) return (decimal)cell.GetDouble();
        var text = DecimalComma.Replace(cell.GetString().Trim(), "$1.$2");
        return decimal.TryParse(text, NumberStyles.Any, CultureInfo.InvariantCulture, out var d) ? d : null;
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
        return cell.OptionalString();
    }
}
