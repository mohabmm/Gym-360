using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Domain.Entities;

namespace GymApp.Modules.Scheduling.Application.DTOs;

/// <summary>
/// Session summary shape returned to mobile and web clients.
/// <see cref="ScheduledAt"/> is the canonical client-facing timestamp; clients should treat it
/// as gym-local wall-clock combined with the gym's timezone (MVP assumes Africa/Cairo).
/// </summary>
public sealed record SessionDto
{
    public required Guid Id { get; init; }
    public required Guid GymId { get; init; }
    public required Guid TrainerId { get; init; }
    public required Guid MemberId { get; init; }
    public required DateTime ScheduledAt { get; init; }
    public required int DurationMinutes { get; init; }
    public required string SessionType { get; init; }
    public required string? Focus { get; init; }
    public required string Status { get; init; }
    public required bool IsRecurring { get; init; }
    public required DateTime CreatedAt { get; init; }

    /// <summary>pt.dual_session_logging: None | Pending | Confirmed | Disputed | Reversed</summary>
    public string MemberConfirmation { get; init; } = "None";
    public bool IsQuickLog { get; init; }

    /// <summary>What the member wrote when they said the session did not happen: sent to the desk's review list only.</summary>
    public string? DisputeReason { get; init; }

    /// <summary>The coach who recorded it may still undo it himself (the same day); after that the desk takes it back.</summary>
    public bool CanUndo { get; init; }

    /// <summary>What the member said after it: how hard it was (1-10) and their note to the coach.</summary>
    public int? MemberExertion { get; init; }
    public string? MemberNote { get; init; }

    /// <summary>Set once the session stopped counting: who took it back, when and why.</summary>
    public SessionTakenBackDto? TakenBack { get; init; }

    /// <summary>The package that counted it. Only the desk is told, to say what taking it back will do.</summary>
    public Guid? PackageId { get; init; }

    /// <summary>What every list of sessions says about one.</summary>
    internal static SessionDto Of(Session session) => new()
    {
        Id = session.Id,
        GymId = session.GymId,
        TrainerId = session.TrainerId,
        MemberId = session.MemberId,
        ScheduledAt = GymLocalTime.ToUtc(session.ScheduledDate, session.ScheduledTime),
        DurationMinutes = session.DurationMinutes,
        SessionType = session.SessionType.ToString(),
        Focus = session.Focus,
        Status = session.Status.ToString(),
        IsRecurring = session.IsRecurring,
        CreatedAt = session.CreatedAt,
        MemberConfirmation = session.MemberConfirmation.ToString(),
        IsQuickLog = session.IsQuickLog,
    };
}
