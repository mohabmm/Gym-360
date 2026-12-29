namespace GymApp.Modules.Identity.Shared;

/// <summary>
/// Per-request check used by the API host's JWT validation: is this user locked out
/// (suspended or deleted by a platform admin)? Backed by a short-lived cache so a
/// suspension takes effect on the user's very next request instead of when their
/// access token expires. Unknown users are NOT blocked.
/// </summary>
public interface IUserAccessGuard
{
    Task<bool> IsBlockedAsync(Guid userId, CancellationToken cancellationToken = default);

    /// <summary>
    /// Did this receptionist, manager or coach stop working at the gym their token is for? The token
    /// lives on for up to an hour after they left. Someone never known to the gym has not left it.
    /// </summary>
    Task<bool> HasLeftGymAsync(Guid userId, Guid gymId, CancellationToken cancellationToken = default);
}
