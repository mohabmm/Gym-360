namespace GymApp.Modules.Scheduling.Domain.ValueObjects;

/// <summary>A session the coach says already happened.</summary>
public sealed record QuickLog(SessionParticipants Participants, SessionSchedule Schedule, string? Notes)
{
    /// <summary>From <see cref="QuickLogSlot"/>, so the same tap sent twice is one row; otherwise a new one.</summary>
    public Guid Id { get; init; } = Guid.NewGuid();
}
