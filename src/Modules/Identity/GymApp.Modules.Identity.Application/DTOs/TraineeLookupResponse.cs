namespace GymApp.Modules.Identity.Application.DTOs;

/// <summary>
/// Identity preview returned by staff-lookup so reception can confirm a returning
/// member's identity before re-linking them (the "Add existing member" flow). Only
/// populated for users whose role is Trainee.
/// </summary>
public sealed record TraineeLookupResponse
{
    public required Guid UserId { get; init; }
    public required string FirstName { get; init; }
    public required string LastName { get; init; }
    public required string Email { get; init; }
    public required string Phone { get; init; }

    /// <summary>
    /// Gym where this trainee currently holds an ACTIVE membership, if any. Used by the
    /// re-link endpoint to reject an active-elsewhere trainee up front (One-Gym rule)
    /// BEFORE mutating gym state, so no partial membership is left behind.
    /// </summary>
    public required Guid? ActiveGymId { get; init; }

    /// <summary>The desk typed their email and another phone.</summary>
    public bool FoundByEmail { get; init; }

    /// <summary>Every gym they are or were a member of.</summary>
    public required IReadOnlyCollection<Guid> Gyms { get; init; }

    /// <summary>
    /// What the desk of <paramref name="gymId"/> may read. A gym the person never belonged to gets only
    /// enough to ask "is this you?": first name, first letter of the last one, and a masked email. The phone
    /// is the one the desk typed; found by the email it is masked too, down to its last three digits.
    /// </summary>
    public TraineeLookupResponse SeenBy(Guid gymId) => Gyms.Contains(gymId)
        ? this
        : this with
        {
            LastName = LastName.Length == 0 ? "" : $"{LastName[0]}.",
            Email = $"{Email[0]}***{Email[Email.IndexOf('@')..]}",
            Phone = FoundByEmail ? $"***{Phone[^3..]}" : Phone,
        };
}
