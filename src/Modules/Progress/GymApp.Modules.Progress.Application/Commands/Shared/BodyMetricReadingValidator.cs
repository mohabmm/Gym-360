using FluentValidation;
using GymApp.Modules.Progress.Application.DTOs;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Application.Commands.Shared;

/// <summary>
/// Rejects readings no human body has (typos like 820 kg or a 9 cm waist). The bounds are wider than
/// the apps' per-field ranges so the apps are always the stricter side.
/// </summary>
internal sealed class BodyMetricReadingValidator : AbstractValidator<IBodyMetricReading>
{
    internal const decimal MinWeightKg = 20;
    internal const decimal MaxWeightKg = 350;
    internal const decimal MinWeightLbs = 44;
    internal const decimal MaxWeightLbs = 772;
    internal const decimal MinBodyFat = 2;
    internal const decimal MaxBodyFat = 75;
    internal const int MaxNotesLength = 500;
    internal const int MaxDaysBack = 365;

    public BodyMetricReadingValidator()
    {
        RuleFor(x => x.Date)
            .NotEmpty()
            .Must(BeWithinRecordableWindow)
            .WithMessage($"Date must be today or within the last {MaxDaysBack} days.");

        // No unit is kilos; an unknown one is not, or 400 pounds would be kept as 400 kg.
        RuleFor(x => x.WeightUnit)
            .Must(unit => string.IsNullOrEmpty(unit) || ProgressNames.Read<WeightUnit>(unit) is not null)
            .WithMessage("The weight unit must be Kg or Lbs.");

        RuleFor(x => x.Weight!.Value)
            .InclusiveBetween(MinWeightKg, MaxWeightKg)
            .When(x => x.Weight.HasValue && !IsPounds(x.WeightUnit))
            .OverridePropertyName(nameof(IBodyMetricReading.Weight));
        RuleFor(x => x.Weight!.Value)
            .InclusiveBetween(MinWeightLbs, MaxWeightLbs)
            .When(x => x.Weight.HasValue && IsPounds(x.WeightUnit))
            .OverridePropertyName(nameof(IBodyMetricReading.Weight));

        RuleFor(x => x.BodyFatPercentage!.Value)
            .InclusiveBetween(MinBodyFat, MaxBodyFat)
            .When(x => x.BodyFatPercentage.HasValue)
            .OverridePropertyName(nameof(IBodyMetricReading.BodyFatPercentage));

        RuleFor(x => x.Measurements!)
            .SetValidator(new BodyMeasurementsValidator())
            .When(x => x.Measurements is not null);

        RuleFor(x => x.Notes)
            .MaximumLength(MaxNotesLength)
            .When(x => x.Notes is not null);
    }

    private static bool IsPounds(string? unit) =>
        unit is not null && unit.StartsWith("lb", StringComparison.OrdinalIgnoreCase);

    // One day of slack for clients ahead of UTC (Egypt is UTC+2/+3); reads use the same latest day.
    private static bool BeWithinRecordableWindow(DateOnly date)
    {
        var latest = ProgressDates.LatestRecordable();
        return date <= latest && date >= latest.AddDays(-1 - MaxDaysBack);
    }
}
