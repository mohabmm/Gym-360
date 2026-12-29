using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.IntegrationEvents;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Modules.Scheduling.Application.Commands.CancelSession;

internal sealed class CancelSessionCommandHandler : ICommandHandler<CancelSessionCommand>
{
    private readonly ISessionRepository _sessionRepository;
    private readonly IGymSessionPolicyService _gymSessionPolicyService;
    private readonly IDateTimeProvider _dateTimeProvider;
    private readonly ISchedulingUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _integrationEvents;

    public CancelSessionCommandHandler(
        ISessionRepository sessionRepository,
        IGymSessionPolicyService gymSessionPolicyService,
        IDateTimeProvider dateTimeProvider,
        ISchedulingUnitOfWork unitOfWork,
        IIntegrationEventPublisher integrationEvents)
    {
        _sessionRepository = sessionRepository;
        _gymSessionPolicyService = gymSessionPolicyService;
        _dateTimeProvider = dateTimeProvider;
        _unitOfWork = unitOfWork;
        _integrationEvents = integrationEvents;
    }

    public Task<Result> Handle(CancelSessionCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result> HandleOnceAsync(CancelSessionCommand request, CancellationToken cancellationToken)
    {
        var session = await _sessionRepository.GetByIdAsync(request.SessionId, cancellationToken);

        if (session is null)
            return Result.Failure(SchedulingErrors.SessionNotFound(request.SessionId));

        var policy = await _gymSessionPolicyService.GetPolicyAsync(session.GymId, cancellationToken);

        var cancellationWindowHours = policy?.CancellationWindowHours ?? 24;

        // ScheduledDate/ScheduledTime are gym-local wall-clock; convert to UTC before
        // comparing with UtcNow.
        var sessionUtc = GymLocalTime.ToUtc(session.ScheduledDate.ToDateTime(session.ScheduledTime));

        var hoursUntilSession = (sessionUtc - _dateTimeProvider.UtcNow).TotalHours;
        var isLateCancellation = IsChargeableLateCancel(
            session, request.CancelledBy, hoursUntilSession < cancellationWindowHours);

        var reason = request.Reason ?? "No reason provided";

        var result = session.Cancel(new SessionCancellation(reason, request.CancelledBy, isLateCancellation));
        if (result.IsFailure)
            return result;

        _sessionRepository.Update(session);

        // Status is set by session.Cancel above, so the late-cancel decision is known before
        // commit. Enqueue before SaveChanges so the event commits to the outbox in this
        // transaction and is delivered durably (with retry) by the outbox processor.
        if (isLateCancellation && session.Status == SessionStatus.LateCancelled)
        {
            _integrationEvents.Enqueue(
                new SessionLateCancelledIntegrationEvent(
                    session.Id,
                    session.TrainerId,
                    session.MemberId,
                    session.GymId,
                    request.CancelledBy,
                    session.ScheduledDate));
        }

        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success();
    }

    /// <summary>
    /// A late cancel takes a session off the member's package, so it only counts when the
    /// member cancels a session the coach already accepted. A coach declining a request or
    /// cancelling, or a member withdrawing a request the coach never accepted, is a plain cancel.
    /// </summary>
    private static bool IsChargeableLateCancel(Session session, Guid cancelledBy, bool insideWindow) =>
        insideWindow
        && cancelledBy == session.MemberId
        && session.Status == SessionStatus.Confirmed;
}
