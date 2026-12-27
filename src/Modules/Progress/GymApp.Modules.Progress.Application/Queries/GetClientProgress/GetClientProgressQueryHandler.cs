using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Application.DTOs;
using GymApp.Modules.Progress.Application.Mappers;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;
using GymApp.Modules.Progress.Application.Queries.Shared;
using GymApp.Modules.Progress.Application.Services;

namespace GymApp.Modules.Progress.Application.Queries.GetClientProgress;

internal sealed class GetClientProgressQueryHandler : IQueryHandler<GetClientProgressQuery, ClientProgressResponse>
{
    private readonly IBodyMetricEntryRepository _metricRepository;
    private readonly IProgressPhotoRepository _photoRepository;
    private readonly IStreakRepository _streakRepository;
    private readonly ITrainerAssignmentLookup _assignments;
    private readonly IDateTimeProvider _clock;

    public GetClientProgressQueryHandler(
        IBodyMetricEntryRepository metricRepository,
        IProgressPhotoRepository photoRepository,
        IStreakRepository streakRepository,
        ITrainerAssignmentLookup assignments,
        IDateTimeProvider clock)
    {
        _metricRepository = metricRepository;
        _photoRepository = photoRepository;
        _streakRepository = streakRepository;
        _assignments = assignments;
        _clock = clock;
    }

    public async Task<Result<ClientProgressResponse>> Handle(
        GetClientProgressQuery request,
        CancellationToken cancellationToken)
    {
        // A coach sees only clients with an active package with them.
        var subject = new ProgressSubject(request.ClientId, request.GymId, request.TrainerId);
        var denied = await ProgressAccess.CheckCoachAsync(_assignments, subject, cancellationToken);
        if (denied != Error.None)
            return Result.Failure<ClientProgressResponse>(denied);

        var allMetrics = await _metricRepository.GetByUserAsync(
            request.ClientId, request.GymId, ProgressDates.AllTime(), cancellationToken);

        var ordered = allMetrics.OrderBy(m => m.Date).ToList();

        var latest = ordered.LastOrDefault();
        BodyMetricDto? latestDto = latest is not null ? ProgressMapper.ToDto(latest) : null;

        // Take last 10 entries for recent metrics
        var recentMetrics = ordered
            .TakeLast(10)
            .Select(ProgressMapper.ToDto)
            .ToList();

        var changes = BodyMetricChanges.Between(ordered);

        int photoCount = await _photoRepository.GetCountAsync(
            request.ClientId, request.GymId, cancellationToken);

        var workoutStreak = await _streakRepository.GetByUserAndTypeAsync(
            request.ClientId, request.GymId, StreakType.DailyWorkout, cancellationToken);

        var today = ProgressCalendar.DateOf(_clock.UtcNow);
        var response = new ClientProgressResponse(
            request.ClientId,
            latestDto,
            recentMetrics,
            photoCount,
            workoutStreak?.CurrentOn(today) ?? 0,
            workoutStreak?.LongestStreak ?? 0,
            changes.WeightChange,
            changes.BodyFatChange);

        return Result.Success(response);
    }
}
