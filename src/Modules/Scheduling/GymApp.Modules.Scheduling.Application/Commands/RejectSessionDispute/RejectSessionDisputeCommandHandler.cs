using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;

namespace GymApp.Modules.Scheduling.Application.Commands.RejectSessionDispute;

internal sealed class RejectSessionDisputeCommandHandler : ICommandHandler<RejectSessionDisputeCommand>
{
    private readonly ISessionRepository _sessions;
    private readonly ISchedulingUnitOfWork _unitOfWork;

    public RejectSessionDisputeCommandHandler(ISessionRepository sessions, ISchedulingUnitOfWork unitOfWork)
    {
        _sessions = sessions;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result> Handle(RejectSessionDisputeCommand request, CancellationToken cancellationToken)
    {
        var session = await _sessions.GetByIdAsync(request.SessionId, cancellationToken);
        if (session is null || session.GymId != request.GymId)
            return Result.Failure(SchedulingErrors.SessionNotFound(request.SessionId));

        var result = session.RejectDispute();
        if (result.IsFailure)
            return result;

        _sessions.Update(session);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }
}
