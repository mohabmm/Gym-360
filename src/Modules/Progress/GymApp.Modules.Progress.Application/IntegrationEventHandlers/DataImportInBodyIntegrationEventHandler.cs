using GymApp.Modules.Identity.Shared;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using MediatR;
using Microsoft.Extensions.Logging;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Application.IntegrationEventHandlers;

internal sealed class DataImportInBodyIntegrationEventHandler : INotificationHandler<DataImportInBodyIntegrationEvent>
{
    private readonly IBodyMetricEntryRepository _repository;
    private readonly IGymMemberLookup _memberLookup;
    private readonly IProgressUnitOfWork _unitOfWork;
    private readonly ILogger<DataImportInBodyIntegrationEventHandler> _logger;

    public DataImportInBodyIntegrationEventHandler(
        IBodyMetricEntryRepository repository,
        IGymMemberLookup memberLookup,
        IProgressUnitOfWork unitOfWork,
        ILogger<DataImportInBodyIntegrationEventHandler> logger)
    {
        _repository = repository;
        _memberLookup = memberLookup;
        _unitOfWork = unitOfWork;
        _logger = logger;
    }

    public async Task Handle(DataImportInBodyIntegrationEvent n, CancellationToken ct)
    {
        var memberId = await _memberLookup.GetUserIdByMemberNumberAsync(n.GymId, n.MemberNumber, ct);
        if (memberId is null)
        {
            _logger.LogWarning(
                "DataImport job {JobId} row {Row}: member '{MemberNumber}' not found — InBody row skipped",
                n.ImportJobId, n.RowNumber, n.MemberNumber);
            return;
        }

        var saved = await SaveScanAsync(n, memberId.Value, ct);
        if (saved.IsFailure)
        {
            _logger.LogWarning(
                "DataImport job {JobId} row {Row}: InBody create failed: {Error}",
                n.ImportJobId, n.RowNumber, saved.Error);
            return;
        }

        await _unitOfWork.SaveChangesAsync(ct);
    }

    /// <summary>
    /// One entry per member per day: a day already logged (or a sheet imported twice) takes the
    /// scan's values and keeps the tape, the same as a scan from the app.
    /// </summary>
    private async Task<Result> SaveScanAsync(DataImportInBodyIntegrationEvent n, Guid memberId, CancellationToken ct)
    {
        var date = DateOnly.FromDateTime(n.MeasuredAt);
        var existing = await _repository.GetByUserAndDateAsync(memberId, n.GymId, date, ct);
        if (existing is not null)
        {
            var merged = existing.RecordInBodyScan(ReadingOf(n), memberId);
            if (merged.IsSuccess)
                _repository.Update(existing);
            return merged;
        }

        var created = BodyMetricEntry.Create(new BodyMetricEntryDetails
        {
            UserId = memberId,
            GymId = n.GymId,
            Date = date,
            Source = MetricSource.InBodyScan,
            LoggedBy = memberId,
            Reading = ReadingOf(n)
        });
        if (created.IsSuccess)
            await _repository.AddAsync(created.Value, ct);
        return created;
    }

    private static BodyMetricReading ReadingOf(DataImportInBodyIntegrationEvent n) => new()
    {
        Weight = n.WeightKg,
        WeightUnit = WeightUnit.Kg,
        BodyFatPercentage = n.BodyFatPercentage,
        Measurements = null,
        Composition = new BodyComposition
        {
            SkeletalMuscleMassKg = n.SkeletalMuscleMassKg,
            BodyWaterKg = n.BodyWaterKg
        },
        Notes = BuildNotes(n)
    };

    private static string? BuildNotes(DataImportInBodyIntegrationEvent n)
    {
        var parts = new List<string>();
        if (n.VisceralFatLevel.HasValue) parts.Add($"Visceral: {n.VisceralFatLevel}");
        if (n.Bmi.HasValue) parts.Add($"BMI: {n.Bmi}");
        if (n.BasalMetabolicRate.HasValue) parts.Add($"BMR: {n.BasalMetabolicRate}");
        if (!string.IsNullOrWhiteSpace(n.Notes)) parts.Add(n.Notes);
        return parts.Count == 0 ? null : string.Join(" | ", parts);
    }
}
