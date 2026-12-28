using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Application.Commands.Shared;

/// <summary>
/// Saves a member's body metrics for a day. One entry per member per day (unique index): when the
/// day already has one, the new reading replaces it (latest wins) instead of failing with a conflict.
/// </summary>
internal sealed class BodyMetricWriter
{
    private readonly IBodyMetricEntryRepository _repository;
    private readonly IProgressUnitOfWork _unitOfWork;

    public BodyMetricWriter(IBodyMetricEntryRepository repository, IProgressUnitOfWork unitOfWork)
    {
        _repository = repository;
        _unitOfWork = unitOfWork;
    }

    /// <summary>The id of the day's entry, new or revised.</summary>
    public async Task<Result<Guid>> SaveAsync(BodyMetricEntryDetails details, CancellationToken cancellationToken)
    {
        var existing = await _repository.GetByUserAndDateAsync(details.UserId, details.GymId, details.Date, cancellationToken);
        if (existing is not null)
        {
            var revised = existing.Revise(details.Reading, details.Source, details.LoggedBy);
            if (revised.IsFailure)
                return Result.Failure<Guid>(revised.Error);
            _repository.Update(existing);
            await _unitOfWork.SaveChangesAsync(cancellationToken);
            return Result.Success(existing.Id);
        }

        var created = BodyMetricEntry.Create(details);
        if (created.IsFailure)
            return Result.Failure<Guid>(created.Error);
        await _repository.AddAsync(created.Value, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(created.Value.Id);
    }

    /// <summary>
    /// The coach may record while no coach measured the member before <paramref name="date"/>: the first
    /// check-in, and correcting it the same day. What the member logged alone before does not count.
    /// </summary>
    public async Task<bool> IsFirstCheckInAsync(Guid userId, Guid gymId, DateOnly date, CancellationToken cancellationToken)
    {
        var earlier = await _repository.GetByUserAsync(userId, gymId, new DateRange(DateOnly.MinValue, date.AddDays(-1)), cancellationToken);
        return earlier.All(e => e.Source != MetricSource.TrainerMeasured);
    }
}
