using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.IntegrationEventHandlers;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Application.Progress;

/// <summary>Excel/Odoo InBody rows land in the real composition columns, not only in notes.</summary>
public sealed class DataImportInBodyHandlerTests
{
    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();
    private readonly IBodyMetricEntryRepository _entries = Substitute.For<IBodyMetricEntryRepository>();
    private readonly IProgressUnitOfWork _unitOfWork = Substitute.For<IProgressUnitOfWork>();

    private Task Import(string memberNumber = "7824", decimal? weight = 80m)
    {
        var lookup = Substitute.For<IGymMemberLookup>();
        lookup.GetUserIdByMemberNumberAsync(_gym, "7824", Arg.Any<CancellationToken>()).Returns(_member);
        return new DataImportInBodyIntegrationEventHandler(
                _entries, lookup, _unitOfWork, NullLogger<DataImportInBodyIntegrationEventHandler>.Instance)
            .Handle(new DataImportInBodyIntegrationEvent(
                Guid.NewGuid(), 2, _gym, memberNumber, new DateTime(2026, 10, 1), WeightKg: weight, BodyFatPercentage: 18m,
                SkeletalMuscleMassKg: 35m, VisceralFatLevel: null, Bmi: null, BasalMetabolicRate: null, BodyWaterKg: 45m, Notes: null), default);
    }

    [Fact]
    public async Task Imported_row_is_saved_without_a_made_up_note()
    {
        await Import();

        await _entries.Received(1).AddAsync(
            Arg.Is<BodyMetricEntry>(e => e.UserId == _member && e.Weight == 80m && e.Notes == null), Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // A member has one entry per day. Importing the same sheet twice, or a day he already logged in
    // the app, used to add a second one: the database refused it and the row was lost.
    [Fact]
    public async Task A_day_already_logged_takes_the_scan_and_keeps_the_tape()
    {
        var tape = new BodyMeasurements { Waist = 90m, MeasurementUnit = MeasurementUnit.Cm };
        var existing = BodyMetricEntry.Create(new BodyMetricEntryDetails
        {
            UserId = _member, GymId = _gym, Date = new DateOnly(2026, 10, 1), Source = MetricSource.SelfReported, LoggedBy = _member,
            Reading = new BodyMetricReading { Weight = 82m, WeightUnit = WeightUnit.Kg, Measurements = tape },
        }).Value;
        _entries.GetByUserAndDateAsync(_member, _gym, new DateOnly(2026, 10, 1), Arg.Any<CancellationToken>()).Returns(existing);

        await Import();

        await _entries.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
        _entries.Received(1).Update(existing);
        existing.Weight.Should().Be(80m);
        existing.Composition!.SkeletalMuscleMassKg.Should().Be(35m);
        existing.Measurements.Should().Be(tape);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData("9999", 80)] // nobody has this member number
    [InlineData("7824", 0)] // a weight of zero
    public async Task A_row_that_makes_no_sense_is_skipped(string memberNumber, int weight)
    {
        await Import(memberNumber, weight);

        await _entries.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task Imported_row_fills_muscle_and_water_and_keeps_the_rest_in_notes()
    {
        var gymId = Guid.NewGuid();
        var memberId = Guid.NewGuid();
        var repository = Substitute.For<IBodyMetricEntryRepository>();
        var lookup = Substitute.For<IGymMemberLookup>();
        lookup.GetUserIdByMemberNumberAsync(gymId, "7824", Arg.Any<CancellationToken>()).Returns(memberId);
        BodyMetricEntry? saved = null;
        await repository.AddAsync(Arg.Do<BodyMetricEntry>(e => saved = e), Arg.Any<CancellationToken>());

        var handler = new DataImportInBodyIntegrationEventHandler(
            repository, lookup, Substitute.For<IProgressUnitOfWork>(),
            NullLogger<DataImportInBodyIntegrationEventHandler>.Instance);

        await handler.Handle(new DataImportInBodyIntegrationEvent(
            Guid.NewGuid(), 2, gymId, "7824", new DateTime(2026, 10, 1),
            WeightKg: 80m, BodyFatPercentage: 18m, SkeletalMuscleMassKg: 35m, VisceralFatLevel: 7m,
            Bmi: 25m, BasalMetabolicRate: 1700m, BodyWaterKg: 45m, Notes: null), default);

        saved!.Source.Should().Be(MetricSource.InBodyScan);
        saved.Composition.Should().Be(new BodyComposition { SkeletalMuscleMassKg = 35m, BodyWaterKg = 45m });
        saved.Notes.Should().Be("Visceral: 7 | BMI: 25 | BMR: 1700");
    }
}
