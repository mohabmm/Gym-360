namespace GymApp.Modules.Identity.Application.DTOs;

/// <summary>
/// Identity preview returned by staff-lookup so reception can confirm a returning
/// member's identity before re-linking them (the "Add existing member" flow). Only
/// populated for users whose role is Trainee.
/// </summary>
public sealed record TraineeLookupResponse(
    Guid UserId,
    string FirstName,
    string LastName,
    string Email,
    string Phone,
    // Gym where this trainee currently holds an ACTIVE membership, if any. Used by the
    // re-link endpoint to reject an active-elsewhere trainee up front (One-Gym rule)
    // BEFORE mutating gym state, so no partial membership is left behind.
    Guid? ActiveGymId,
    // Every gym they are or were a member of.
    IReadOnlyCollection<Guid> Gyms)
{
    /// <summary>
    /// What the desk of <paramref name="gymId"/> may read. A gym the person never belonged to gets only
    /// enough to ask "is this you?": first name, first letter of the last one, and a masked email.
    /// </summary>
    public TraineeLookupResponse SeenBy(Guid gymId) => Gyms.Contains(gymId)
        ? this
        : this with { LastName = $"{LastName.FirstOrDefault()}.", Email = $"{Email[0]}***{Email[Email.IndexOf('@')..]}" };
}
