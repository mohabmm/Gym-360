namespace GymApp.Modules.Scheduling.Domain.ValueObjects;

/// <summary>A session the member came to, its day and who trained them.</summary>
public sealed record AttendedSession(Guid Id, DateOnly Date, Guid TrainerId = default);
