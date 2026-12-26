namespace GymApp.Modules.Identity.Shared;

/// <summary>
/// Cross-module contract to mutate user profile fields. Implementation lives in
/// the Identity module. Use from gym-staff flows where staff update a member's
/// display name or phone from within a gym-scoped endpoint.
/// </summary>
public interface IUserProfileUpdater
{
    /// <summary>
    /// Applies the changes, or none of them: an invalid phone or a phone another account
    /// already uses refuses the whole update. A blank phone means "leave the phone as it is".
    /// </summary>
    Task<UserProfileUpdateOutcome> UpdateAsync(
        Guid userId,
        UserProfileChanges changes,
        CancellationToken cancellationToken = default);
}
