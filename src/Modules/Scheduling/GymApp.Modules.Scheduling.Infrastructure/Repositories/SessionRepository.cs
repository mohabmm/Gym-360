using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Scheduling.Infrastructure.Repositories;

internal sealed class SessionRepository : ISessionRepository
{
    private readonly SchedulingDbContext _dbContext;

    public SessionRepository(SchedulingDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<Session?> GetByIdAsync(
        Guid id,
        CancellationToken cancellationToken = default)
    {
        return await _dbContext.Sessions
            .Include(s => s.TrainerLog)
            .Include(s => s.MemberLog)
            .Include(s => s.ExerciseLogs)
            .FirstOrDefaultAsync(s => s.Id == id, cancellationToken);
    }

    public async Task<IReadOnlyList<Session>> GetByTrainerAsync(
        Guid trainerId,
        GymDateRange range,
        CancellationToken cancellationToken = default)
    {
        return await InChronologicalOrder(SessionsWithLogsIn(range).Where(s => s.TrainerId == trainerId))
            .ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<Session>> GetByMemberAsync(
        Guid memberId,
        GymDateRange range,
        CancellationToken cancellationToken = default)
    {
        return await InChronologicalOrder(SessionsWithLogsIn(range).Where(s => s.MemberId == memberId))
            .ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<Session>> GetByGymAsync(
        GymDateRange range,
        CancellationToken cancellationToken = default)
    {
        return await InChronologicalOrder(SessionsWithLogsIn(range)).ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<Session>> GetCompletedWithExerciseLogsByMemberAsync(
        MemberInGym member,
        CancellationToken cancellationToken = default)
    {
        return await InChronologicalOrder(_dbContext.Sessions
                .AsNoTracking()
                .Include(s => s.ExerciseLogs)
                .Include(s => s.TrainerLog)
                .Where(s => s.MemberId == member.MemberId
                    && s.GymId == member.GymId
                    && s.Status == SessionStatus.Completed
                    // A session the desk reversed did not happen: neither did its weights.
                    && s.MemberConfirmation != MemberConfirmationStatus.Reversed
                    && s.ExerciseLogs.Any()))
            .ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<AttendedSession>> GetAttendedByMemberAsync(
        MemberInGym member,
        CancellationToken cancellationToken = default) =>
        await InChronologicalOrder(_dbContext.Sessions
                .AsNoTracking()
                .Where(s => s.MemberId == member.MemberId
                    && s.GymId == member.GymId
                    && s.Status == SessionStatus.Completed
                    && s.MemberConfirmation != MemberConfirmationStatus.Reversed))
            .Select(s => new AttendedSession(s.Id, s.ScheduledDate, s.TrainerId))
            .ToListAsync(cancellationToken);

    public Task<bool> HasSessionWithMemberAsync(
        SessionParticipants participants,
        CancellationToken cancellationToken = default) =>
        _dbContext.Sessions
            .AsNoTracking()
            .AnyAsync(s => s.TrainerId == participants.TrainerId
                && s.MemberId == participants.MemberId
                && s.GymId == participants.GymId, cancellationToken);

    public async Task<IReadOnlyList<Session>> GetUpcomingByTrainerAsync(
        Guid trainerId,
        CancellationToken cancellationToken = default)
    {
        return await InChronologicalOrder(UpcomingActiveSessions().Where(s => s.TrainerId == trainerId))
            .ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<Session>> GetUpcomingByMemberAsync(
        Guid memberId,
        CancellationToken cancellationToken = default)
    {
        return await InChronologicalOrder(UpcomingActiveSessions().Where(s => s.MemberId == memberId))
            .ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<Session>> GetByDateAndTrainerAsync(
        Guid trainerId,
        DateOnly date,
        CancellationToken cancellationToken = default)
    {
        return await _dbContext.Sessions
            .AsNoTracking()
            .Where(s => s.TrainerId == trainerId && s.ScheduledDate == date)
            .OrderBy(s => s.ScheduledTime)
            .ToListAsync(cancellationToken);
    }

    public Task<Session?> FindQuickLogAtAsync(
        SessionParticipants participants,
        SessionSchedule schedule,
        CancellationToken cancellationToken = default) =>
        QuickLogsAt(participants, schedule)
            .FirstOrDefaultAsync(s => s.MemberConfirmation != MemberConfirmationStatus.Reversed, cancellationToken);

    public Task<int> CountReversedQuickLogsAtAsync(
        SessionParticipants participants,
        SessionSchedule schedule,
        CancellationToken cancellationToken = default) =>
        QuickLogsAt(participants, schedule)
            .CountAsync(s => s.MemberConfirmation == MemberConfirmationStatus.Reversed, cancellationToken);

    public Task<int> CountQuickLogsAsync(SessionParticipants participants, CancellationToken cancellationToken = default) =>
        QuickLogsOf(participants).CountAsync(cancellationToken);

    private IQueryable<Session> QuickLogsOf(SessionParticipants participants) =>
        _dbContext.Sessions
            .AsNoTracking()
            .Where(s => s.GymId == participants.GymId
                        && s.TrainerId == participants.TrainerId
                        && s.MemberId == participants.MemberId
                        && s.IsQuickLog);

    private IQueryable<Session> QuickLogsAt(SessionParticipants participants, SessionSchedule schedule) =>
        QuickLogsOf(participants)
            .Where(s => s.ScheduledDate == schedule.Date
                        && s.ScheduledTime == schedule.Time);

    public Task<Session?> FindRecentQuickLogAsync(
        Guid trainerId,
        Guid memberId,
        DateTime sinceUtc,
        CancellationToken cancellationToken = default) =>
        _dbContext.Sessions
            .Where(s => s.TrainerId == trainerId && s.MemberId == memberId)
            .Where(s => s.IsQuickLog && s.CreatedAt >= sinceUtc)
            // A session the desk reversed did not happen: logging again right after is a new session.
            .Where(s => s.MemberConfirmation != MemberConfirmationStatus.Reversed)
            .OrderByDescending(s => s.CreatedAt)
            .FirstOrDefaultAsync(cancellationToken);

    public async Task<IReadOnlyList<Session>> GetByMemberConfirmationAsync(
        Guid gymId,
        MemberConfirmationStatus status,
        CancellationToken cancellationToken = default) =>
        await _dbContext.Sessions
            .AsNoTracking()
            .Where(s => s.GymId == gymId && s.MemberConfirmation == status)
            .OrderByDescending(s => s.ScheduledDate)
            .ThenByDescending(s => s.ScheduledTime)
            .ToListAsync(cancellationToken);

    public async Task AddAsync(
        Session session,
        CancellationToken cancellationToken = default)
    {
        await _dbContext.Sessions.AddAsync(session, cancellationToken);
    }

    public void Update(Session session)
    {
        _dbContext.Sessions.Update(session);
    }

    public async Task<int> GetCountByStatusAsync(
        Guid trainerId,
        SessionStatus status,
        GymDateRange range,
        CancellationToken cancellationToken = default)
    {
        return await SessionsIn(range)
            .AsNoTracking()
            .CountAsync(s => s.TrainerId == trainerId && s.Status == status, cancellationToken);
    }

    public async Task<int> GetReversedCountAsync(
        Guid trainerId,
        GymDateRange range,
        CancellationToken cancellationToken = default)
    {
        return await SessionsIn(range)
            .AsNoTracking()
            .CountAsync(
                s => s.TrainerId == trainerId
                    && s.Status == SessionStatus.Completed
                    && s.MemberConfirmation == MemberConfirmationStatus.Reversed,
                cancellationToken);
    }

    private IQueryable<Session> SessionsIn(GymDateRange range) =>
        _dbContext.Sessions
            .Where(s => s.GymId == range.GymId)
            .Where(s => s.ScheduledDate >= range.From && s.ScheduledDate <= range.To);

    private IQueryable<Session> SessionsWithLogsIn(GymDateRange range) =>
        SessionsIn(range)
            .AsNoTracking()
            .Include(s => s.TrainerLog)
            .Include(s => s.MemberLog);

    /// <summary>Tracked: who deletes the account has these cancelled, and a cancel is saved against the state it was read in.</summary>
    private IQueryable<Session> UpcomingActiveSessions()
    {
        var today = GymLocalTime.Today();

        return _dbContext.Sessions
            .Where(s => s.ScheduledDate >= today)
            .Where(s => s.Status != SessionStatus.CancelledByTrainer
                && s.Status != SessionStatus.CancelledByMember
                && s.Status != SessionStatus.LateCancelled
                && s.Status != SessionStatus.NoShow
                && s.Status != SessionStatus.Completed);
    }

    // Sessions recorded "now" share the current quarter-hour slot: the one recorded first came first.
    private static IOrderedQueryable<Session> InChronologicalOrder(IQueryable<Session> sessions) =>
        sessions
            .OrderBy(s => s.ScheduledDate)
            .ThenBy(s => s.ScheduledTime)
            .ThenBy(s => s.CreatedAt);
}
