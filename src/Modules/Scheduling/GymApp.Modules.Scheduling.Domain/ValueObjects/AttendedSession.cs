namespace GymApp.Modules.Scheduling.Domain.ValueObjects;

/// <summary>A session the member came to, and its day.</summary>
public sealed record AttendedSession(Guid Id, DateOnly Date);
