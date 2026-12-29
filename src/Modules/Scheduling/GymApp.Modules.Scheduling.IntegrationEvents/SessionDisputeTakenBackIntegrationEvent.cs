using GymApp.Common.Domain;

namespace GymApp.Modules.Scheduling.IntegrationEvents;

/// <summary>The trainee said by mistake that they did not attend, and confirmed the session before the desk answered.</summary>
public sealed record SessionDisputeTakenBackIntegrationEvent(
    Guid SessionId,
    Guid TrainerId,
    Guid MemberId,
    Guid GymId) : IIntegrationEvent;
