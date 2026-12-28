namespace GymApp.Modules.Identity.Application.DTOs;

public sealed record UserProfileResponse
{
    public required Guid Id { get; init; }
    public required string Email { get; init; }
    public required string Phone { get; init; }
    public required string FirstName { get; init; }
    public required string LastName { get; init; }
    public required string? ProfilePhotoUrl { get; init; }
    public required string? DateOfBirth { get; init; }
    public required string Gender { get; init; }
    public required string Role { get; init; }
    public required string Status { get; init; }
    public required string Language { get; init; }
    public required List<GymMembershipDto> GymMemberships { get; init; }

    /// <summary>Somebody else chose their password, or it is the shared first one: ask for a new one before anything else.</summary>
    public bool OnFirstPassword { get; init; }

    /// <summary>Only when <see cref="OnFirstPassword"/>: they may put it off for now.</summary>
    public bool CanSkipNewPassword { get; init; }
}
