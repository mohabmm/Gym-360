namespace GymApp.Modules.Identity.Shared;

/// <summary>
/// Cross-module contract to resolve a gym-scoped member number to a user id.
/// Used by data-import event handlers in Billing / Progress to associate
/// imported rows with the user created by the Identity handler.
/// Implementation lives in the Identity module infrastructure.
/// </summary>
public interface IGymMemberLookup
{
    /// <summary>
    /// The active member holding <paramref name="memberNumber"/> at the gym. Coaches have no member
    /// number, so a gym's sheet names them by phone: a value that is no member's number is also
    /// looked up as the phone of one of the gym's active coaches.
    /// </summary>
    Task<Guid?> GetUserIdByMemberNumberAsync(
        Guid gymId,
        string memberNumber,
        CancellationToken cancellationToken = default);
}
