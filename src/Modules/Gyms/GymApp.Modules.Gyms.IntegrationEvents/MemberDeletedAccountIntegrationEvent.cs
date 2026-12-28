using GymApp.Common.Domain;

namespace GymApp.Modules.Gyms.IntegrationEvents;

/// <summary>A member deleted the account from the app, and is no longer on the gym's list.</summary>
public sealed record MemberDeletedAccountIntegrationEvent(Guid GymId, Guid MemberId) : IIntegrationEvent;
