using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Scheduling.Application.Queries.GetSessionParticipants;

/// <summary>The coach and member of a session, used by the endpoints to check who may act on it.</summary>
public sealed record SessionParticipants(Guid TrainerId, Guid MemberId);

public sealed record GetSessionParticipantsQuery(Guid SessionId) : IQuery<SessionParticipants>;
