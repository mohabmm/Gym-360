using GymApp.Common.Domain;

namespace GymApp.Modules.Identity.Domain.Events;

/// <summary>
/// Somebody was given a new first password: by their gym, or an owner by the super admin (no gym).
/// Kept with the module's other events, so it can be looked up who did it, to whom and when. It
/// never holds the password.
/// </summary>
public sealed record FirstPasswordGivenDomainEvent(Guid UserId, Guid? GymId, Guid GivenBy) : IDomainEvent;
