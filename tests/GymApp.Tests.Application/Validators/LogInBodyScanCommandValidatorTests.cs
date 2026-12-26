using GymApp.Modules.Progress.Application.Commands.LogInBodyScan;

namespace GymApp.Tests.Application.Validators;

/// <summary>
/// An InBody sheet is read by a camera, so a misread number or date must be caught here.
/// Null in the table means the sheet is accepted.
/// </summary>
public sealed class LogInBodyScanCommandValidatorTests
{
    private static readonly InBodyScanValues Full = new(80m, 178m, 18.5m, 35m, 45m);
    private static readonly InBodyScanValues Nothing = new(null, null, null, null, null);
    private static readonly LogInBodyScanCommand Scan = new(Guid.NewGuid(), Guid.NewGuid(), new DateOnly(2026, 11, 14), Full, null);

    private static void Check(LogInBodyScanCommand command, string? field) =>
        new LogInBodyScanCommandValidator().Validate(command).Errors.Select(e => e.PropertyName).Distinct()
            .Should().Equal(field is null ? [] : [field]);

    public static TheoryData<InBodyScanValues, string?> Sheets => new()
    {
        { Full, null },
        { Nothing, "Values" },
        { Nothing with { WeightKg = 80m }, null },
        { Nothing with { HeightCm = 178m }, null },
        { Nothing with { BodyFatPercentage = 18.5m }, null },
        { Nothing with { SkeletalMuscleMassKg = 35m }, null },
        { Nothing with { BodyWaterKg = 45m }, null },
        { Full with { WeightKg = 0m }, "Values.WeightKg" },
        { Full with { WeightKg = 820m }, "Values.WeightKg" }, // "82.0" read without its point
        { Full with { HeightCm = 49m }, "Values.HeightCm" },
        { Full with { HeightCm = 251m }, "Values.HeightCm" },
        { Full with { BodyFatPercentage = -1m }, "Values.BodyFatPercentage" },
        { Full with { BodyFatPercentage = 101m }, "Values.BodyFatPercentage" },
        { Full with { SkeletalMuscleMassKg = 0m }, "Values.SkeletalMuscleMassKg" },
        { Full with { BodyWaterKg = 0m }, "Values.BodyWaterKg" },
    };

    [Theory]
    [MemberData(nameof(Sheets))]
    public void Values_on_the_sheet(InBodyScanValues values, string? field) => Check(Scan with { Values = values }, field);

    [Fact]
    public void The_request_says_whose_scan_it_is_and_has_values()
    {
        Check(Scan with { UserId = Guid.Empty }, "UserId");
        Check(Scan with { GymId = Guid.Empty }, "GymId");
        Check(Scan with { Notes = new string('x', 501) }, "Notes");
        Check(Scan with { Values = null! }, "Values");
    }

    // An old sheet from years ago is welcome. A date in the future was saved and then shown nowhere:
    // every screen reads entries up to today.
    [Fact]
    public void The_sheet_date_is_not_in_the_future()
    {
        var today = DateOnly.FromDateTime(DateTime.UtcNow);

        Check(Scan with { Date = today }, null);
        Check(Scan with { Date = new DateOnly(2019, 5, 1) }, null);
        Check(Scan with { Date = today.AddDays(2) }, "Date");
        Check(Scan with { Date = default }, "Date");
    }
}
