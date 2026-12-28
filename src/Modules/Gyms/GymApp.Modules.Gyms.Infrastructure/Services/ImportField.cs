using ClosedXML.Excel;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

/// <summary>
/// One named cell of an import row. An empty cell is fine where the value is optional; one that says
/// something we can't read is never passed over: the gym finds it, by name, in the error file.
/// </summary>
internal sealed record ImportField(ImportRow Row, int Column, string Name)
{
    private IXLCell Cell => Row.Cell(Column);

    /// <summary>An unreadable date refuses the whole row: money must not land on today by mistake.</summary>
    public DateTime? OptionalDate()
    {
        var date = Cell.DateTimeOrNull();
        return date is null && Cell.OptionalString() is { } text
            ? throw new FormatException($"{Name} '{text}' is not a date")
            : date;
    }

    /// <summary>The row must have this number; the gym reads which cell it is, not "cast is not valid".</summary>
    public double RequiredNumber() =>
        Cell.DecimalOrNull() is { } number
            ? (double)number
            : throw new FormatException($"{Name} '{Cell.OptionalString()}' is not a number");

    /// <summary>An unreadable date is reported and the rest of the row is still imported.</summary>
    public DateTime? DateOrReported(string whatHappensInstead)
    {
        var date = Cell.DateTimeOrNull();
        if (date is null && Cell.WrittenOrNull() is { } text)
            Row.AddError(Name, $"'{text}' is not a date ({whatHappensInstead})");
        return date;
    }

    /// <summary>An unreadable number is reported and the rest of the row is still imported.</summary>
    public decimal? NumberOrReported()
    {
        var number = Cell.DecimalOrNull();
        if (number is null && Cell.WrittenOrNull() is { } text)
            Row.AddError(Name, $"'{text}' is not a number (left empty)");
        return number;
    }
}
