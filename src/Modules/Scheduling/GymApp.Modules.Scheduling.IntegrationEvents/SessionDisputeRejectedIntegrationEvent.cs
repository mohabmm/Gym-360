using GymApp.Common.Domain;

namespace GymApp.Modules.Scheduling.IntegrationEvents;

/// <summary>
/// pt.dual_session_logging: the desk checked a disputed session and it did happen. It stays counted, so
/// only the member who objected has to hear of it.
/// </summary>
public sealed record SessionDisputeRejectedIntegrationEvent(
    Guid SessionId,
    Guid TrainerId,
    Guid MemberId,
    Guid GymId) : IIntegrationEvent;
