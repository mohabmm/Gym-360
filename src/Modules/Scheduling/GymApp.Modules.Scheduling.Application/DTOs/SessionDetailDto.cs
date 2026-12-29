namespace GymApp.Modules.Scheduling.Application.DTOs;

public sealed record SessionDetailDto(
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
    string? RecurrenceRule,
    string? CancellationReason,
    DateTime? CancelledAt,
    DateTime CreatedAt,
    TrainerLogDto? TrainerLog,
    MemberLogDto? MemberLog,
    IReadOnlyList<SessionExerciseLogDto> ExerciseLogs,
    string MemberConfirmation = "None",
    bool IsQuickLog = false,
    string? DisputeReason = null,
    string? DayLabel = null,
    bool CanUndo = false)
{
    /// <summary>It was recorded and stopped counting, and the coach did that himself; otherwise the desk did.</summary>
    public bool TakenBackByCoach { get; init; }

    /// <summary>As the member reads it: without what the desk wrote about taking it back.</summary>
    public SessionDetailDto ForMember() => MemberConfirmation == "Reversed" ? this with { CancellationReason = null } : this;
}
