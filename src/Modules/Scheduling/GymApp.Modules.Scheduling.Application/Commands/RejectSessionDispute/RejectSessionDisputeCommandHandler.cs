using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Modules.Scheduling.Application.Commands.RejectSessionDispute;

internal sealed class RejectSessionDisputeCommandHandler : ICommandHandler<RejectSessionDisputeCommand>
{
    private readonly ISessionRepository _sessions;
    private readonly IIntegrationEventPublisher _integrationEvents;
    private readonly ISchedulingUnitOfWork _unitOfWork;

    public RejectSessionDisputeCommandHandler(
        ISessionRepository sessions, IIntegrationEventPublisher integrationEvents, ISchedulingUnitOfWork unitOfWork)
    {
        _sessions = sessions;
        _integrationEvents = integrationEvents;
        _unitOfWork = unitOfWork;
    }

    public Task<Result> Handle(RejectSessionDisputeCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result> HandleOnceAsync(RejectSessionDisputeCommand request, CancellationToken cancellationToken)
    {
        var session = await _sessions.GetByIdAsync(request.SessionId, cancellationToken);
        if (session is null || session.GymId != request.GymId)
            return Result.Failure(SchedulingErrors.SessionNotFound(request.SessionId));

        var result = session.RejectDispute();
        if (result.IsFailure)
            return result;

        _sessions.Update(session);
        _integrationEvents.Enqueue(new SessionDisputeRejectedIntegrationEvent(
            session.Id, session.TrainerId, session.MemberId, session.GymId));
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }
}
