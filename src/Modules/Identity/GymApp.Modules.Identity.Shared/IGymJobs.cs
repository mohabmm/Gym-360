namespace GymApp.Modules.Identity.Shared;

/// <summary>
/// The sign-in of somebody who works at a gym (reception, managers, coaches) when that ends.
/// Implementation lives in Identity.
/// </summary>
public interface IGymJobs
{
    /// <summary>
    /// They no longer work at the gym: from the next request on, no phone of theirs acts there, and the
    /// account is free for another gym. Their name stays on what they did. Done again, or for someone
    /// who came back after <paramref name="leftAtUtc"/>, it changes nothing.
    /// </summary>
    Task EndAsync(Guid gymId, Guid userId, DateTime leftAtUtc, CancellationToken cancellationToken = default);

    /// <summary>Did they ever work at this gym? Also true after they left.</summary>
    Task<bool> HasWorkedAtAsync(Guid gymId, Guid userId, CancellationToken cancellationToken = default);
}
