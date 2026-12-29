namespace GymApp.Modules.Scheduling.IntegrationEvents;

/// <summary>A session taken back without the trainee having disputed it: who did it, which day it was on, and the desk's reason.</summary>
public sealed record SessionTakenBack(bool ByCoach, DateOnly Day, string? Reason);
