using GymApp.Common.Domain;

namespace GymApp.Modules.Identity.Domain.Events;

/// <summary>
/// The desk gave a member or a coach a new first password. Kept with the module's other events, so it
/// can be looked up who did it, to whom and when. It never holds the password.
/// </summary>
public sealed record FirstPasswordGivenDomainEvent(Guid UserId, Guid GymId, Guid GivenBy) : IDomainEvent;
