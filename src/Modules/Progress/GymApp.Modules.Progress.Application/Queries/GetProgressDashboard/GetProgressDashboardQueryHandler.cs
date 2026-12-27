using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.DTOs;
using GymApp.Modules.Progress.Application.Mappers;
using GymApp.Modules.Progress.Application.Queries.Shared;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Application.Queries.GetProgressDashboard;

internal sealed class GetProgressDashboardQueryHandler : IQueryHandler<GetProgressDashboardQuery, ProgressDashboardResponse>
{
    private readonly IBodyMetricEntryRepository _metricRepository;
    private readonly IProgressPhotoRepository _photoRepository;
    private readonly IStreakRepository _streakRepository;
    private readonly IDateTimeProvider _clock;

    public GetProgressDashboardQueryHandler(
        IBodyMetricEntryRepository metricRepository,
        IProgressPhotoRepository photoRepository,
        IStreakRepository streakRepository,
        IDateTimeProvider clock)
    {
        _metricRepository = metricRepository;
        _photoRepository = photoRepository;
        _streakRepository = streakRepository;
        _clock = clock;
    }

    public async Task<Result<ProgressDashboardResponse>> Handle(
        GetProgressDashboardQuery request,
        CancellationToken cancellationToken)
    {
        var latest = await _metricRepository.GetLatestAsync(
            request.UserId, request.GymId, cancellationToken);

        BodyMetricDto? latestDto = latest is not null ? ProgressMapper.ToDto(latest) : null;

        // Get all metrics to compute weight/body fat change from first entry
        var allMetrics = await _metricRepository.GetByUserAsync(
            request.UserId, request.GymId, ProgressDates.AllTime(), cancellationToken);

        var changes = BodyMetricChanges.Between(allMetrics.OrderBy(m => m.Date).ToList());

        int photoCount = await _photoRepository.GetCountAsync(
            request.UserId, request.GymId, cancellationToken);

        var workoutStreak = await _streakRepository.GetByUserAndTypeAsync(
            request.UserId, request.GymId, StreakType.DailyWorkout, cancellationToken);

        var checkInStreak = await _streakRepository.GetByUserAndTypeAsync(
            request.UserId, request.GymId, StreakType.DailyCheckIn, cancellationToken);

        var today = ProgressCalendar.DateOf(_clock.UtcNow);
        var response = new ProgressDashboardResponse(
            latestDto,
            changes.WeightChange,
            changes.BodyFatChange,
            photoCount,
            workoutStreak?.CurrentOn(today) ?? 0,
            workoutStreak?.LongestStreak ?? 0,
            checkInStreak?.CurrentOn(today) ?? 0,
            checkInStreak?.LongestStreak ?? 0);

        return Result.Success(response);
    }
}
