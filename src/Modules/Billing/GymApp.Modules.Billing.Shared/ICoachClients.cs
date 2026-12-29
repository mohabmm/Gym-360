namespace GymApp.Modules.Billing.Shared;

/// <summary>A member who still has sessions to train with a coach.</summary>
public sealed record CoachClient(Guid MemberId, int SessionsLeft);

/// <summary>The coach a member goes on with.</summary>
public sealed record ClientMove(Guid MemberId, Guid ToTrainerId);

/// <summary>The coach whose clients are asked about or handed over, in one gym.</summary>
public sealed record CoachAtGym(Guid GymId, Guid TrainerId);

/// <summary>What a coach has on hand: who, how much is left, and how much was trained this month.</summary>
public sealed record CoachWork(IReadOnlyList<CoachClient> Clients, int SessionsThisMonth);

/// <summary>
/// A coach's clients and their sessions left, and handing them to another coach when the coach stops
/// working at the gym. Implementation lives in Billing.
/// </summary>
public interface ICoachClients
{
    Task<CoachWork> GetAsync(CoachAtGym coach, CancellationToken cancellationToken = default);

    /// <summary>
    /// The sessions left go to the coach named for each member. Nothing is sold: price, payments and
    /// counts stay as they are. Done again, it changes nothing.
    /// </summary>
    Task HandOverAsync(CoachAtGym from, IReadOnlyCollection<ClientMove> clients, CancellationToken cancellationToken = default);
}
