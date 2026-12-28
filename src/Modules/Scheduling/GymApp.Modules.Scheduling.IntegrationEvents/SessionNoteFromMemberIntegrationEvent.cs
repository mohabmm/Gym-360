using GymApp.Common.Domain;

namespace GymApp.Modules.Scheduling.IntegrationEvents;

/// <summary>After a session the member wrote their coach a note ("my knee hurt"). The words stay on the session.</summary>
public sealed record SessionNoteFromMemberIntegrationEvent(
    Guid SessionId,
    Guid TrainerId,
    Guid MemberId,
    Guid GymId) : IIntegrationEvent;
