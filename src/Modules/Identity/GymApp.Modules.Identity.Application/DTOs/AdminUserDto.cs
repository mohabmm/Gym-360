namespace GymApp.Modules.Identity.Application.DTOs;

// Shape mirrors the frontend AdminUser type (packages/@gymapp/ui/src/types/user.ts).
// firstNameAr/lastNameAr/phone are optional since we don't track Arabic names on the backend yet.
public sealed record AdminUserDto
{
    public required Guid Id { get; init; }
    public required string Email { get; init; }
    public required string? Phone { get; init; }
    public required string FirstName { get; init; }
    public required string LastName { get; init; }
    public required string FirstNameAr { get; init; }
    public required string LastNameAr { get; init; }
    public required string Role { get; init; }
    public required string? AdminRole { get; init; }
    public required string Status { get; init; }
    public required string CreatedAt { get; init; }
    public required string? LastLoginAt { get; init; }
    public required bool IsYou { get; init; }
    public required IReadOnlyList<AdminUserGymDto> Gyms { get; init; }

    /// <summary>A moment kept in UTC, said as UTC.</summary>
    internal static string? When(DateTime? moment) =>
        moment is { } utc ? DateTime.SpecifyKind(utc, DateTimeKind.Utc).ToString("O") : null;
}

public sealed record AdminUserGymDto(Guid Id, string Name);
