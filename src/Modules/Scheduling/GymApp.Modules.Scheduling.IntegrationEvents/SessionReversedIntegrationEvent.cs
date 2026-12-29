using GymApp.Common.Domain;

namespace GymApp.Modules.Scheduling.IntegrationEvents;

/// <summary>
/// pt.dual_session_logging: a session stopped counting; Billing gives the package session back.
/// <paramref name="TakenBack"/> is null when the desk accepted the trainee's dispute.
/// </summary>
public sealed record SessionReversedIntegrationEvent(
    Guid SessionId,
    Guid TrainerId,
    Guid MemberId,
    Guid GymId,
    SessionTakenBack? TakenBack = null) : IIntegrationEvent;
