using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;

namespace GymApp.Modules.Identity.Application.DTOs;

public sealed record UserResponse
{
    public required Guid Id { get; init; }
    public required string Email { get; init; }
    public required string FirstName { get; init; }
    public required string LastName { get; init; }
    public required string Role { get; init; }
    public Guid? GymId { get; init; }
    public string? GymName { get; init; }
    public string? PrincipalType { get; init; }
    public Guid? OwnerId { get; init; }
    public IReadOnlyList<OwnedGymSummary>? OwnedGyms { get; init; }
    public string? DashboardMode { get; init; }

    /// <summary>Somebody else chose their password, or it is the shared first one: ask for a new one before anything else.</summary>
    public bool OnFirstPassword { get; init; }

    /// <summary>Only when <see cref="OnFirstPassword"/>: they may put it off for now.</summary>
    public bool CanSkipNewPassword { get; init; }

    /// <summary>Who they are, with nothing yet about a gym or a password.</summary>
    internal static UserResponse Of(User user) => new()
    {
        Id = user.Id,
        Email = user.Email.Value,
        FirstName = user.FirstName,
        LastName = user.LastName,
        Role = user.Role.ToRoleClaim()
    };
}

public sealed record OwnedGymSummary(
    Guid GymId,
    string Name,
    string Slug,
    string SchemaPrefix);

