namespace GymApp.Modules.Gyms.Shared;

/// <summary>
/// Cross-module contract used by non-Gyms handlers to validate that a caller
/// is an active member of a gym and that the gym is not suspended, without
/// crossing module boundaries into the Gyms domain.
/// Implementation lives in the Gyms module infrastructure.
/// </summary>
public interface IGymMembershipChecker
{
    /// <summary>On the gym's list, and the account is not deleted.</summary>
    Task<bool> IsActiveMemberAsync(Guid gymId, Guid userId, CancellationToken cancellationToken = default);

    Task<bool> IsGymSuspendedAsync(Guid gymId, CancellationToken cancellationToken = default);

    Task<bool> IsMemberFrozenAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken = default);

    /// <summary>
    /// Returns the user ids of every member who can come and train: the gym's list without who deleted
    /// the account. Used by
    /// non-Gyms handlers that need to fan a gym-wide event out per member (e.g.
    /// announcement → personal notifications) without reaching into the Gyms domain.
    /// </summary>
    Task<IReadOnlyList<Guid>> GetMemberIdsAsync(Guid gymId, CancellationToken cancellationToken = default);

    /// <summary>
    /// Everyone on the desk's list, also who deleted the account and still has something open with the gym.
    /// </summary>
    Task<IReadOnlyList<Guid>> GetListedMemberIdsAsync(Guid gymId, CancellationToken cancellationToken = default);

    /// <summary>The user ids of every coach currently working at the gym.</summary>
    Task<IReadOnlyList<Guid>> GetTrainerIdsAsync(Guid gymId, CancellationToken cancellationToken = default);
}
