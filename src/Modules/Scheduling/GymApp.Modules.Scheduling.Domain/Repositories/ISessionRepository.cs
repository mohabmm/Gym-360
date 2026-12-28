using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Modules.Scheduling.Domain.Repositories;

public interface ISessionRepository
{
    Task<Session?> GetByIdAsync(
        Guid id,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<Session>> GetByTrainerAsync(
        Guid trainerId,
        GymDateRange range,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<Session>> GetByMemberAsync(
        Guid memberId,
        GymDateRange range,
        CancellationToken cancellationToken = default);

    /// <summary>Every session of the gym in the range (the staff list with no trainer or member filter).</summary>
    Task<IReadOnlyList<Session>> GetByGymAsync(
        GymDateRange range,
        CancellationToken cancellationToken = default);

    /// <summary>pt.exercise_progress: the member's completed sessions in a gym that have exercise logs, oldest first, read-only.</summary>
    Task<IReadOnlyList<Session>> GetCompletedWithExerciseLogsByMemberAsync(
        MemberInGym member,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Every session the member had in a gym, oldest first, with or without its exercises written
    /// down: "session 7" is the seventh the member came to. Reversed ones did not happen.
    /// </summary>
    Task<IReadOnlyList<AttendedSession>> GetAttendedByMemberAsync(
        MemberInGym member,
        CancellationToken cancellationToken = default);

    /// <summary>True when the trainer has at least one session with the member in this gym.</summary>
    Task<bool> HasSessionWithMemberAsync(
        SessionParticipants participants,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<Session>> GetUpcomingByTrainerAsync(
        Guid trainerId,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<Session>> GetUpcomingByMemberAsync(
        Guid memberId,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<Session>> GetByDateAndTrainerAsync(
        Guid trainerId,
        DateOnly date,
        CancellationToken cancellationToken = default);

    /// <summary>A quick-logged, not reversed session for the same coach and client in the same slot (date + start).</summary>
    Task<Session?> FindQuickLogAtAsync(
        SessionParticipants participants,
        SessionSchedule schedule,
        CancellationToken cancellationToken = default);

    /// <summary>How many quick-logged sessions of this coach and trainee in this very slot the desk reversed.</summary>
    Task<int> CountReversedQuickLogsAtAsync(
        SessionParticipants participants,
        SessionSchedule schedule,
        CancellationToken cancellationToken = default);

    /// <summary>How many sessions the coach ever recorded for this client, reversed ones included, so it never goes down.</summary>
    Task<int> CountQuickLogsAsync(SessionParticipants participants, CancellationToken cancellationToken = default);

    /// <summary>The latest quick-logged, not reversed session for the same coach and client since <paramref name="sinceUtc"/> (double-tap guard).</summary>
    Task<Session?> FindRecentQuickLogAsync(
        Guid trainerId,
        Guid memberId,
        DateTime sinceUtc,
        CancellationToken cancellationToken = default);

    /// <summary>Sessions in the gym with the given trainee-confirmation state (desk review list).</summary>
    Task<IReadOnlyList<Session>> GetByMemberConfirmationAsync(
        Guid gymId,
        MemberConfirmationStatus status,
        CancellationToken cancellationToken = default);

    Task AddAsync(
        Session session,
        CancellationToken cancellationToken = default);

    void Update(Session session);

    Task<int> GetCountByStatusAsync(
        Guid trainerId,
        SessionStatus status,
        GymDateRange range,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// The trainer's completed sessions the desk reversed after a dispute. Their status stays
    /// Completed, but they did not happen, so completed counts leave them out.
    /// </summary>
    Task<int> GetReversedCountAsync(
        Guid trainerId,
        GymDateRange range,
        CancellationToken cancellationToken = default);
}
