namespace GymApp.Modules.Gyms.Shared;

/// <summary>What a gym's plan counts: members, coaches and desk accounts.</summary>
public enum GymSeat
{
    Member,
    Trainer,
    Staff,
}

/// <summary>A gym that has used every seat of one kind: how many it has and how many its plan allows.</summary>
public sealed record FullSeats(string Resource, int Taken, int Limit);

/// <summary>
/// Lets Identity ask for a free seat before it makes somebody an account in the gym. Asked only
/// afterwards, the refusal left an account behind that signed in to the gym like any other.
/// Implementation lives in the Gyms module.
/// </summary>
public interface IGymSeats
{
    /// <summary>Null while there is room for one more.</summary>
    Task<FullSeats?> FindFullAsync(Guid gymId, GymSeat seat, CancellationToken cancellationToken = default);
}
