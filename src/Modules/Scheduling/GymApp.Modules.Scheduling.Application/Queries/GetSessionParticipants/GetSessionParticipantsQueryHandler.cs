using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;

namespace GymApp.Modules.Scheduling.Application.Queries.GetSessionParticipants;

internal sealed class GetSessionParticipantsQueryHandler
    : IQueryHandler<GetSessionParticipantsQuery, SessionParticipants>
{
    private readonly ISessionRepository _sessionRepository;

    public GetSessionParticipantsQueryHandler(ISessionRepository sessionRepository)
    {
        _sessionRepository = sessionRepository;
    }

    public async Task<Result<SessionParticipants>> Handle(
        GetSessionParticipantsQuery request,
        CancellationToken cancellationToken)
    {
        var session = await _sessionRepository.GetByIdAsync(request.SessionId, cancellationToken);

        return session is null
            ? Result.Failure<SessionParticipants>(SchedulingErrors.SessionNotFound(request.SessionId))
            : Result.Success(new SessionParticipants(session.TrainerId, session.MemberId));
    }
}
