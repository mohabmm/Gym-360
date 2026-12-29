using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;

namespace GymApp.Modules.Scheduling.Application.Queries.GetSessionDetail;

internal sealed class GetSessionDetailQueryHandler
    : IQueryHandler<GetSessionDetailQuery, SessionDetailDto>
{
    private readonly ISessionRepository _sessionRepository;

    public GetSessionDetailQueryHandler(ISessionRepository sessionRepository)
    {
        _sessionRepository = sessionRepository;
    }

    public async Task<Result<SessionDetailDto>> Handle(
        GetSessionDetailQuery request,
        CancellationToken cancellationToken)
    {
        var session = await _sessionRepository.GetByIdAsync(request.SessionId, cancellationToken);

        if (session is null)
            return Result.Failure<SessionDetailDto>(
                SchedulingErrors.SessionNotFound(request.SessionId));

        var detail = new SessionDetailDto
        {
            Id = session.Id,
            GymId = session.GymId,
            TrainerId = session.TrainerId,
            MemberId = session.MemberId,
            ScheduledAt = GymLocalTime.ToUtc(session.ScheduledDate, session.ScheduledTime),
            DurationMinutes = session.DurationMinutes,
            SessionType = session.SessionType.ToString(),
            Focus = session.Focus,
            Status = session.Status.ToString(),
            IsRecurring = session.IsRecurring,
            RecurrenceRule = session.RecurrenceRule,
            CancellationReason = session.CancellationReason,
            CancelledAt = session.CancelledAt,
            CreatedAt = session.CreatedAt,
            TrainerLog = ToDto(session.TrainerLog),
            MemberLog = ToDto(session.MemberLog),
            ExerciseLogs = session.ExerciseLogs.OrderBy(l => l.OrderIndex).Select(ToDto).ToList(),
            MemberConfirmation = session.MemberConfirmation.ToString(),
            IsQuickLog = session.IsQuickLog,
            DisputeReason = session.DisputeReason,
            DayLabel = session.DayLabel,
            CanUndo = session.MayBeUndoneOn(GymLocalTime.DayAt(DateTime.UtcNow)),
            TakenBackByCoach = session.TakenBackBy == session.TrainerId,
        };

        return Result.Success(detail);
    }

    private static TrainerLogDto? ToDto(TrainerLog? log) =>
        log is null
            ? null
            : new TrainerLogDto(
                log.Id,
                log.ExercisesPerformed,
                log.ActualVsPlanned,
                log.ClientEffortRating,
                log.Feedback,
                log.TechniqueNotes,
                log.AreasToImprove,
                log.NextSessionFocus,
                log.AttendanceConfirmed,
                log.LoggedAt);

    private static MemberLogDto? ToDto(MemberLog? log) =>
        log is null
            ? null
            : new MemberLogDto(
                log.Id,
                log.Rating,
                log.PerceivedExertion,
                log.PersonalNotes,
                log.Discomfort,
                log.Satisfaction,
                log.LoggedAt);

    private static SessionExerciseLogDto ToDto(SessionExerciseLog log) => SessionExerciseLogMapper.ToDto(log);
}
