namespace GymApp.Modules.Progress.Application.DTOs;

/// <summary>
/// The member's goal. The event and expected fields are pt.goal_roadmap: the date they train
/// toward and the coach's expected change in kg by then (null = not set).
/// </summary>
public sealed record ProgressGoalDto(
    string Goal,
    decimal? TargetWeight,
    Guid SetBy,
    DateTime UpdatedAt,
    string? EventType = null,
    DateOnly? EventDate = null,
    string? EventLabel = null,
    decimal? ExpectedMinKg = null,
    decimal? ExpectedMaxKg = null,
    Guid? ExpectedSetBy = null);
