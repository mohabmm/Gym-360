using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Modules.Scheduling.Application.Commands.LogMemberSession;

internal sealed class LogMemberSessionCommandHandler : ICommandHandler<LogMemberSessionCommand>
{
    private readonly ISessionRepository _sessionRepository;
    private readonly IIntegrationEventPublisher _integrationEvents;
    private readonly ISchedulingUnitOfWork _unitOfWork;

    public LogMemberSessionCommandHandler(
        ISessionRepository sessionRepository,
        IIntegrationEventPublisher integrationEvents,
        ISchedulingUnitOfWork unitOfWork)
    {
        _sessionRepository = sessionRepository;
        _integrationEvents = integrationEvents;
        _unitOfWork = unitOfWork;
    }

    public Task<Result> Handle(LogMemberSessionCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result> HandleOnceAsync(LogMemberSessionCommand request, CancellationToken cancellationToken)
    {
        var session = await _sessionRepository.GetByIdAsync(request.SessionId, cancellationToken);

        if (session is null)
            return Result.Failure(SchedulingErrors.SessionNotFound(request.SessionId));

        if (session.MemberId != request.MemberId)
            return Result.Failure(SchedulingErrors.NotSessionOwner);

        var hadNote = HasNote(session);
        var result = session.LogMemberSession(new MemberLogDetails
        {
            Rating = request.Rating,
            PerceivedExertion = request.PerceivedExertion,
            PersonalNotes = request.PersonalNotes,
            Discomfort = request.Discomfort,
            Satisfaction = request.Satisfaction
        });

        if (result.IsFailure)
            return result;

        _sessionRepository.Update(session);
        if (HasNote(session) && !hadNote)
            _integrationEvents.Enqueue(new SessionNoteFromMemberIntegrationEvent(
                session.Id, session.TrainerId, session.MemberId, session.GymId) { Note = session.MemberLog!.PersonalNotes! });
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success();
    }

    private static bool HasNote(Session session) => !string.IsNullOrWhiteSpace(session.MemberLog?.PersonalNotes);
}
