namespace GymApp.Modules.Billing.Shared;

/// <summary>The sessions a member still has in a gym, one entry per package that is not used up.</summary>
public interface ISessionsLeftLookup
{
    Task<IReadOnlyList<SessionsLeft>> GetAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken = default);
}

public sealed record SessionsLeft(Guid TrainerId, int Sessions, bool IsTrial);
