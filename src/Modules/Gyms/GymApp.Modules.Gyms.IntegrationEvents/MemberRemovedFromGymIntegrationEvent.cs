using GymApp.Common.Domain;

namespace GymApp.Modules.Gyms.IntegrationEvents;

public sealed record MemberRemovedFromGymIntegrationEvent(
    Guid GymId,
    Guid MemberId) : IIntegrationEvent;
