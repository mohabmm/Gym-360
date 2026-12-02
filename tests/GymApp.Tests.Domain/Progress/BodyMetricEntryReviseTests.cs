using FluentAssertions;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;
using Xunit;

namespace GymApp.Tests.Domain.Progress;

/// <summary>A second save on the same day replaces that day's reading (latest wins).</summary>
public class BodyMetricEntryReviseTests
{
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();

    private static BodyMetricEntry Entry() => BodyMetricEntry.Create(new BodyMetricEntryDetails
    {
        UserId = Member,
        GymId = Guid.NewGuid(),
        Date = new DateOnly(2026, 12, 2),
        Source = MetricSource.TrainerMeasured,
        LoggedBy = Coach,
        Reading = new BodyMetricReading { Weight = 90m, WeightUnit = WeightUnit.Kg, Notes = "first" }
    }).Value;

    [Fact]
    public void The_new_reading_replaces_the_day_and_records_who_saved_it()
    {
        var entry = Entry();

        var result = entry.Revise(new BodyMetricReading { Weight = 89m, WeightUnit = WeightUnit.Kg }, MetricSource.SelfReported, Member);

        result.IsSuccess.Should().BeTrue();
        entry.Weight.Should().Be(89m);
        entry.Notes.Should().BeNull();
        entry.Source.Should().Be(MetricSource.SelfReported);
        entry.LoggedBy.Should().Be(Member);
    }

    [Fact]
    public void An_invalid_reading_is_refused_and_the_day_is_kept()
    {
        var entry = Entry();

        var result = entry.Revise(new BodyMetricReading { Weight = -1m, WeightUnit = WeightUnit.Kg }, MetricSource.SelfReported, Member);

        result.Error.Should().Be(ProgressErrors.InvalidWeight);
        entry.Weight.Should().Be(90m);
        entry.LoggedBy.Should().Be(Coach);
    }
}
