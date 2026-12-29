namespace GymApp.Modules.Scheduling.Domain.ValueObjects;

/// <summary>A calendar day at the gym, and the UTC instant it began.</summary>
public sealed record GymDay(DateOnly Date, DateTime StartedAtUtc);
