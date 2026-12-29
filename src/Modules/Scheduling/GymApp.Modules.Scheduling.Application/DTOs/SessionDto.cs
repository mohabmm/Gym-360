namespace GymApp.Modules.Scheduling.Application.DTOs;

/// <summary>
/// Session summary shape returned to mobile and web clients.
/// <see cref="ScheduledAt"/> is the canonical client-facing timestamp; clients should treat it
/// as gym-local wall-clock combined with the gym's timezone (MVP assumes Africa/Cairo).
/// </summary>
public sealed record SessionDto(
    Guid Id,
    Guid GymId,
    Guid TrainerId,
    Guid MemberId,
    DateTime ScheduledAt,
    int DurationMinutes,
    string SessionType,
    string? Focus,
    string Status,
    bool IsRecurring,
    DateTime CreatedAt,
    // pt.dual_session_logging: None | Pending | Confirmed | Disputed | Reversed
    string MemberConfirmation = "None",
    bool IsQuickLog = false,
    // What the member wrote when they said the session did not happen: sent to the desk's review list only.
    string? DisputeReason = null,
    // The coach who recorded it may still undo it himself (the same day); after that the desk takes it back.
    bool CanUndo = false,
    // What the member said after it: how hard it was (1-10) and their note to the coach.
    int? MemberExertion = null,
    string? MemberNote = null)
{
    /// <summary>Set once the session stopped counting: who took it back, when and why.</summary>
    public SessionTakenBackDto? TakenBack { get; init; }

    /// <summary>The package that counted it. Only the desk is told, to say what taking it back will do.</summary>
    public Guid? PackageId { get; init; }
}
