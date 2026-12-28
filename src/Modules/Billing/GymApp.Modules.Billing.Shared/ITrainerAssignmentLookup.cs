namespace GymApp.Modules.Billing.Shared;

/// <summary>
/// Resolves the trainer currently assigned to a trainee, per gym. "Assigned"
/// means the trainer on the member's newest Active session package in that gym.
/// Returned as a gymId → trainerId map so callers can resolve multiple
/// memberships in a single round trip. Implementation lives in Billing.
/// </summary>
public interface ITrainerAssignmentLookup
{
    Task<IReadOnlyDictionary<Guid, Guid>> GetAssignedTrainersAsync(
        Guid memberId,
        IEnumerable<Guid> gymIds,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Reverse of <see cref="GetAssignedTrainersAsync"/>: returns the distinct
    /// MemberIds with an Active session package booked against this trainer
    /// in the given gym. Someone the gym removed is no client, whatever sessions they had left.
    /// Empty when the trainer has no live clients.
    /// </summary>
    Task<IReadOnlyList<Guid>> GetClientsForTrainerAsync(
        Guid trainerId,
        Guid gymId,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// How many clients each of the gym's coaches has (<see cref="GetClientsForTrainerAsync"/>), asked
    /// once for the whole list. A coach without clients is not in the answer.
    /// </summary>
    Task<IReadOnlyDictionary<Guid, int>> CountClientsByTrainerAsync(
        Guid gymId,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Is this member on one of the trainer's client lists in the gym? True when the member has
    /// a session package with this trainer there, whatever its status: Active ("My clients",
    /// free trial included) or used up / expired (the coach app's "Finished packages" list, which
    /// still opens the client). The same set GET /billing/packages/my-clients is built from, so a
    /// coach is never refused a client their own app lists. A member with packages only with
    /// other trainers is not this trainer's client.
    /// </summary>
    Task<bool> IsClientOfTrainerAsync(
        Guid trainerId,
        Guid gymId,
        Guid memberId,
        CancellationToken cancellationToken = default);
}
