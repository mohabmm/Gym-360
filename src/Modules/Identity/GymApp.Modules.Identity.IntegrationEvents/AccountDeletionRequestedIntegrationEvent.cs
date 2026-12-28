using GymApp.Common.Domain;

namespace GymApp.Modules.Identity.IntegrationEvents;

/// <param name="MemberOf">The gyms the person was a member of when they deleted the account.</param>
public sealed record AccountDeletionRequestedIntegrationEvent(
    Guid UserId,
    DateTime ScheduledDeletionUtc,
    IReadOnlyList<Guid>? MemberOf = null) : IIntegrationEvent;
