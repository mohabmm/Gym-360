namespace GymApp.Modules.Identity.Shared;

/// <summary>Whom a gym belongs to, as somebody who signs in. Implementation lives in Identity.</summary>
public interface IGymOwnerLookup
{
    /// <summary>The owner's account, or null when nobody signs in as the gym's owner.</summary>
    Task<Guid?> FindOwnerAsync(Guid gymId, CancellationToken cancellationToken = default);
}
