using GymApp.Common.Domain;

namespace GymApp.Modules.Scheduling.IntegrationEvents;

/// <summary>After a session the member wrote their coach a note ("my knee hurt").</summary>
public sealed record SessionNoteFromMemberIntegrationEvent(
    Guid SessionId,
    Guid TrainerId,
    Guid MemberId,
    Guid GymId) : IIntegrationEvent
{
    /// <summary>The member's own words; empty in an event written before the words went with it.</summary>
    public string Note { get; init; } = string.Empty;
}
