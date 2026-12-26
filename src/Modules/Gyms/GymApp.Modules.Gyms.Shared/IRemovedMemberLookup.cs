namespace GymApp.Modules.Gyms.Shared;

/// <summary>
/// Cross-module hook so the Identity module can ask, at sign-in and token refresh, whether a gym
/// has removed a member, without referencing the Gyms domain. Implementation lives in the Gyms
/// module infrastructure.
/// </summary>
public interface IRemovedMemberLookup
{
    /// <summary>
    /// True when the gym removed this member: the gym added them once (their member-number row
    /// is still there, removal keeps it) and they are no longer on the gym's member roster.
    /// Someone the gym never added, and a member the gym added back, are not removed.
    /// </summary>
    Task<bool> IsRemovedAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken = default);
}
