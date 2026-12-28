using GymApp.Common.Domain;

namespace GymApp.Modules.Identity.IntegrationEvents;

/// <summary>
/// The desk gave a member or a coach of the gym a new first password. The app tells them, so a
/// change they did not ask for never passes unseen. It never holds the password.
/// </summary>
public sealed record FirstPasswordGivenIntegrationEvent(Guid UserId, Guid GymId, DateTime GivenAtUtc) : IGymIntegrationEvent;
