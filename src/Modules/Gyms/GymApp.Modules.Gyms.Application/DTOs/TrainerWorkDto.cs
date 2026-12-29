namespace GymApp.Modules.Gyms.Application.DTOs;

/// <summary>What a coach has on hand at the gym. No money: reception reads it too.</summary>
public sealed record TrainerWorkDto(int SessionsThisMonth, int SessionsLeft, IReadOnlyList<TrainerClientDto> Clients);

public sealed record TrainerClientDto(
    Guid MemberId,
    string? FirstName,
    string? LastName,
    string? PhoneNumber,
    string? ProfilePhotoUrl,
    int SessionsLeft);
