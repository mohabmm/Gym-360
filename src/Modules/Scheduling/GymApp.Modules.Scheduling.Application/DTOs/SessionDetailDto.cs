namespace GymApp.Modules.Scheduling.Application.DTOs;

public sealed record SessionDetailDto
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
    public required string? RecurrenceRule { get; init; }
    public required string? CancellationReason { get; init; }
    public required DateTime? CancelledAt { get; init; }
    public required DateTime CreatedAt { get; init; }
    public required TrainerLogDto? TrainerLog { get; init; }
    public required MemberLogDto? MemberLog { get; init; }
    public required IReadOnlyList<SessionExerciseLogDto> ExerciseLogs { get; init; }
    public string MemberConfirmation { get; init; } = "None";
    public bool IsQuickLog { get; init; }
    public string? DisputeReason { get; init; }
    public string? DayLabel { get; init; }
    public bool CanUndo { get; init; }

    /// <summary>It was recorded and stopped counting, and the coach did that himself; otherwise the desk did.</summary>
    public bool TakenBackByCoach { get; init; }

    /// <summary>As the member reads it: without what the desk wrote about taking it back.</summary>
    public SessionDetailDto ForMember() => MemberConfirmation == "Reversed" ? this with { CancellationReason = null } : this;
}
