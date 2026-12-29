using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Modules.Scheduling.Application.Commands.LogSessionExercises;

internal sealed class LogSessionExercisesCommandHandler
    : ICommandHandler<LogSessionExercisesCommand, IReadOnlyList<SessionExerciseLogDto>>
{
    private readonly ISessionRepository _sessionRepository;
    private readonly ISchedulingUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _integrationEvents;

    public LogSessionExercisesCommandHandler(
        ISessionRepository sessionRepository,
        ISchedulingUnitOfWork unitOfWork,
        IIntegrationEventPublisher integrationEvents)
    {
        _sessionRepository = sessionRepository;
        _unitOfWork = unitOfWork;
        _integrationEvents = integrationEvents;
    }

    public Task<Result<IReadOnlyList<SessionExerciseLogDto>>> Handle(LogSessionExercisesCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result<IReadOnlyList<SessionExerciseLogDto>>> HandleOnceAsync(LogSessionExercisesCommand request, CancellationToken cancellationToken)
    {
        var session = await _sessionRepository.GetByIdAsync(request.SessionId, cancellationToken);
        if (session is null)
            return Result.Failure<IReadOnlyList<SessionExerciseLogDto>>(
                SchedulingErrors.SessionNotFound(request.SessionId));

        if (session.TrainerId != request.TrainerId)
            return Result.Failure<IReadOnlyList<SessionExerciseLogDto>>(SchedulingErrors.NotSessionTrainer);

        var labelled = request.DayLabel is null ? Result.Success() : session.SetDayLabel(request.DayLabel);
        if (labelled.IsFailure)
            return Result.Failure<IReadOnlyList<SessionExerciseLogDto>>(labelled.Error);

        var firstLog = session.ExerciseLogs.Count == 0;
        session.ClearExerciseLogs();
        var added = AddLogs(session, request.Items);
        if (added.IsFailure)
            return Result.Failure<IReadOnlyList<SessionExerciseLogDto>>(added.Error);
        var created = added.Value;

        _sessionRepository.Update(session);
        if (firstLog)
            AnnounceRecap(session, created.Count);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        IReadOnlyList<SessionExerciseLogDto> dtos = created
            .OrderBy(l => l.OrderIndex)
            .Select(SessionExerciseLogMapper.ToDto)
            .ToList();

        return Result.Success(dtos);
    }

    private static Result<List<SessionExerciseLog>> AddLogs(Session session, IEnumerable<ExerciseLogItem> items)
    {
        var created = new List<SessionExerciseLog>();
        foreach (var item in items)
        {
            var addResult = session.AddExerciseLog(new ExerciseLogDetails
            {
                ExerciseId = item.ExerciseId,
                ExerciseName = item.ExerciseName,
                ExerciseNameAr = item.ExerciseNameAr,
                OrderIndex = item.OrderIndex,
                Sets = item.Sets,
                Reps = item.Reps,
                Weight = item.Weight,
                Notes = item.Notes,
                Target = item.Target,
                Measure = item.Measure,
                SetEntries = item.SetEntries ?? []
            });

            if (addResult.IsFailure)
                return Result.Failure<List<SessionExerciseLog>>(addResult.Error);

            created.Add(addResult.Value);
        }
        return Result.Success(created);
    }

    /// <summary>
    /// First time the coach logs this session: the member's recap is ready. Enqueued before
    /// SaveChanges so it commits to the outbox with the logs.
    /// </summary>
    private void AnnounceRecap(Session session, int exerciseCount)
    {
        if (exerciseCount == 0)
            return;
        _integrationEvents.Enqueue(new SessionExercisesLoggedIntegrationEvent(
            session.Id, session.GymId, session.TrainerId, session.MemberId, exerciseCount));
    }
}
