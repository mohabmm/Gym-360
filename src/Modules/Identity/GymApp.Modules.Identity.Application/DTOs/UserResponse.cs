namespace GymApp.Modules.Identity.Application.DTOs;

public sealed record UserResponse(
    Guid Id,
    string Email,
    string FirstName,
    string LastName,
    string Role,
    Guid? GymId = null,
    string? GymName = null,
    string? PrincipalType = null,
    Guid? OwnerId = null,
    IReadOnlyList<OwnedGymSummary>? OwnedGyms = null,
    string? DashboardMode = null)
{
    /// <summary>Somebody else chose their password, or it is the shared first one: ask for a new one before anything else.</summary>
    public bool OnFirstPassword { get; init; }

    /// <summary>Only when <see cref="OnFirstPassword"/>: they may put it off for now.</summary>
    public bool CanSkipNewPassword { get; init; }
}

public sealed record OwnedGymSummary(
    Guid GymId,
    string Name,
    string Slug,
    string SchemaPrefix);

