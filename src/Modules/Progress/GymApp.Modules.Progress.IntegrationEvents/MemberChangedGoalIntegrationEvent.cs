using GymApp.Common.Domain;

namespace GymApp.Modules.Progress.IntegrationEvents;

/// <summary>The member set or changed their goal or its date themselves; what the coach expected may no longer fit.</summary>
public sealed record MemberChangedGoalIntegrationEvent(Guid GymId, Guid MemberId, Guid TrainerId) : IIntegrationEvent;
