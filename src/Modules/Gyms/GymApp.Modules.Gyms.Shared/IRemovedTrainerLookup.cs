namespace GymApp.Modules.Gyms.Shared;

/// <summary>
/// Cross-module hook so the Identity module can ask, at sign-in and token refresh, whether a gym
/// has removed a coach, without referencing the Gyms domain. Implementation lives in the Gyms
/// module infrastructure.
/// </summary>
public interface IRemovedTrainerLookup
{
    /// <summary>
    /// True when the gym removed this coach: the gym rejected them (their join request is
    /// Rejected) and they are not on the gym's coach roster. A coach waiting for approval, a
    /// coach with no request at all, and a coach the gym added back are not removed.
    /// </summary>
    Task<bool> IsRemovedAsync(Guid gymId, Guid trainerId, CancellationToken cancellationToken = default);
}
