namespace GymApp.Modules.Identity.Shared;

public sealed record UserProfileInfo
{
    public required Guid Id { get; init; }

    public required string Email { get; init; }

    public required string FirstName { get; init; }

    public required string LastName { get; init; }

    public string? PhoneNumber { get; init; }

    public string? ProfilePhotoUrl { get; init; }

    public required string Role { get; init; }

    public required string Status { get; init; }

    public string? NationalId { get; init; }

    /// <summary>They deleted the account from the app: nobody signs in with it any more.</summary>
    public bool IsDeleted => Status == ProfileStatuses.Deleted;
}

/// <summary>Values of <see cref="UserProfileInfo.Status"/> other modules ask about.</summary>
public static class ProfileStatuses
{
    public const string Deleted = "deleted";
}

/// <summary>
/// Cross-module contract to resolve user ids to roster-level profile info
/// (name, email, phone, photo, role, status) for staff-facing listings such
/// as the trainer client roster or gym admin member pages.
/// Implementation lives in the Identity module infrastructure.
/// </summary>
public interface IUserProfileLookup
{
    Task<UserProfileInfo?> GetProfileAsync(
        Guid userId,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyDictionary<Guid, UserProfileInfo>> GetProfilesAsync(
        IEnumerable<Guid> userIds,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Narrows <paramref name="candidateIds"/> to the ids whose Identity profile matches
    /// a free-text <paramref name="search"/> (full name, each word of the term against the
    /// first or last name, email, or phone digits; Arabic letter variants such as أ/ا, ة/ه
    /// and ى/ي compare equal) and/or a profile <paramref name="status"/> ("active" / "inactive" / "deleted").
    /// Lets staff-facing rosters search/filter the WHOLE membership server-side instead of
    /// paging a capped client-side slice. Order is not guaranteed — the caller re-orders.
    /// "frozen" is a gym-directory concept and is filtered by the caller, not here;
    /// "expired" has no profile backing and applies no constraint.
    /// </summary>
    Task<IReadOnlyList<Guid>> FilterProfileIdsAsync(
        IReadOnlyCollection<Guid> candidateIds,
        string? search,
        string? status,
        CancellationToken cancellationToken = default);
}
