namespace GymApp.Modules.Identity.Application.DTOs;

public sealed record UserProfileResponse(
    Guid Id,
    string Email,
    string Phone,
    string FirstName,
    string LastName,
    string? ProfilePhotoUrl,
    string? DateOfBirth,
    string Gender,
    string Role,
    string Status,
    string Language,
    List<GymMembershipDto> GymMemberships)
{
    /// <summary>Somebody else chose their password, or it is the shared first one: ask for a new one before anything else.</summary>
    public bool OnFirstPassword { get; init; }

    /// <summary>Only when <see cref="OnFirstPassword"/>: they may put it off for now.</summary>
    public bool CanSkipNewPassword { get; init; }
}
