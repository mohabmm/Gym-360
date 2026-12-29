namespace GymApp.Modules.Identity.Shared;

public enum GymJob
{
    /// <summary>Whatever they do at the gym: the desk let go of the person.</summary>
    Any,

    /// <summary>Training clients. Someone at the desk who also trained keeps the job at the desk.</summary>
    Coach
}

/// <summary>Somebody's work at a gym that is over.</summary>
public sealed record EndedJob(Guid GymId, Guid UserId, DateTime LeftAtUtc, GymJob Job = GymJob.Any);

/// <summary>
/// The sign-in of somebody who works at a gym (reception, managers, coaches) when that ends.
/// Implementation lives in Identity.
/// </summary>
public interface IGymJobs
{
    /// <summary>
    /// They no longer do that job at the gym: from the next request on, no phone of theirs acts there, and the
    /// account is free for another gym. Their name stays on what they did. Done again, or for someone
    /// who came back after they left, it changes nothing.
    /// </summary>
    Task EndAsync(EndedJob job, CancellationToken cancellationToken = default);

    /// <summary>Did they ever work at this gym? Also true after they left.</summary>
    Task<bool> HasWorkedAtAsync(Guid gymId, Guid userId, CancellationToken cancellationToken = default);
}
