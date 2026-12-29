using GymApp.Common.Domain;

namespace GymApp.Modules.Gyms.IntegrationEvents;

/// <summary>A receptionist or manager stopped working at the gym.</summary>
public sealed record StaffLeftGymIntegrationEvent(Guid GymId, Guid UserId, DateTime LeftAtUtc) : IIntegrationEvent;
