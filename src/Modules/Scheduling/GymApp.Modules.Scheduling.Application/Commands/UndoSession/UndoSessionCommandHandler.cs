using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Modules.Scheduling.Application.Commands.UndoSession;

/// <summary>The endpoint lets only the session's own coach through.</summary>
internal sealed class UndoSessionCommandHandler : ICommandHandler<UndoSessionCommand>
{
    private readonly ISessionRepository _sessions;
    private readonly IDateTimeProvider _clock;
    private readonly IIntegrationEventPublisher _integrationEvents;
    private readonly ISchedulingUnitOfWork _unitOfWork;

    public UndoSessionCommandHandler(
        ISessionRepository sessions,
        IDateTimeProvider clock,
        IIntegrationEventPublisher integrationEvents,
        ISchedulingUnitOfWork unitOfWork)
    {
        _sessions = sessions;
        _clock = clock;
        _integrationEvents = integrationEvents;
        _unitOfWork = unitOfWork;
    }

    public Task<Result> Handle(UndoSessionCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result> HandleOnceAsync(UndoSessionCommand request, CancellationToken cancellationToken)
    {
        var session = await _sessions.GetByIdAsync(request.SessionId, cancellationToken);
        if (session is null)
            return Result.Failure(SchedulingErrors.SessionNotFound(request.SessionId));

        var result = session.UndoByCoach(GymLocalTime.DayAt(_clock.UtcNow));
        if (result.IsFailure)
            return result;

        _sessions.Update(session);
        _integrationEvents.Enqueue(new SessionReversedIntegrationEvent(
            session.Id, session.TrainerId, session.MemberId, session.GymId,
            new SessionTakenBack(ByCoach: true, session.ScheduledDate, Reason: null)));

        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }
}
