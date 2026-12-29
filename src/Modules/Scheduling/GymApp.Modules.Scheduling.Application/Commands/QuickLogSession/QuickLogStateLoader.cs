using GymApp.Common.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Modules.Scheduling.Application.Commands.QuickLogSession;

/// <summary>
/// What a quick-log decision needs: gym-local now, the requested slot, sessions left with the coach,
/// the same session if it was already recorded, and the turn to record under if it was not.
/// </summary>
internal sealed record QuickLogState(DateTime NowLocal, SessionSchedule Schedule, int? Remaining, Session? Recent, RecordingTurn Turn);

/// <summary>Reads <see cref="QuickLogState"/> for a coach and trainee.</summary>
internal sealed class QuickLogStateLoader
{
    /// <summary>How far a true retry can move the picked start: one step of the app's quarter-hour default.</summary>
    private static readonly TimeSpan RetryStartDrift = TimeSpan.FromMinutes(15);

    private readonly ISessionRepository _sessions;
    private readonly ISessionPackageService _packages;
    private readonly IDateTimeProvider _clock;

    public QuickLogStateLoader(ISessionRepository sessions, ISessionPackageService packages, IDateTimeProvider clock)
    {
        _sessions = sessions;
        _packages = packages;
        _clock = clock;
    }

    /// <param name="doubleTapWindow">
    /// A quick-log by the same coach for the same trainee created within this window counts as
    /// already recorded: always without a picked time (one-tap clients), and with a picked time
    /// when it starts within a quarter hour of the picked start.
    /// With a picked time, the same slot always does.
    /// </param>
    public async Task<QuickLogState> LoadAsync(
        QuickLogSessionCommand request, TimeSpan doubleTapWindow, CancellationToken cancellationToken)
    {
        var nowUtc = _clock.UtcNow;
        var nowLocal = QuickLogSchedule.NowLocal(nowUtc);
        var schedule = QuickLogSchedule.Resolve(request, nowLocal);
        // The turn is taken before anything is read: whoever records in between makes it stale, and saving fails.
        var turn = new RecordingTurn(
            ParticipantsOf(request), await _sessions.CountQuickLogsAsync(ParticipantsOf(request), cancellationToken));
        // Counted after looking for the session: another copy of this tap may be saved in between, and
        // its session must be off the number the coach reads.
        Task<Session?> LookAsync() => FindAlreadyLoggedAsync(request, schedule, nowUtc - doubleTapWindow, cancellationToken);
        var recent = await LookAsync();
        var remaining = await RemainingAsync(request, cancellationToken);
        // Nothing left: the last one may be this very tap, saved by another copy between the two reads.
        if (recent is null && remaining is not > 0)
            recent = await LookAsync();
        return new QuickLogState(nowLocal, schedule, remaining, recent, turn);
    }

    /// <summary>A session of this client, with any coach, that was going on during <paramref name="schedule"/>.</summary>
    public async Task<Session?> FindOverlappingAsync(
        QuickLogSessionCommand request, SessionSchedule schedule, CancellationToken cancellationToken)
    {
        // A session before or after midnight can reach into this day.
        var aroundThatDay = new GymDateRange(request.GymId, schedule.Date.AddDays(-1), schedule.Date.AddDays(1));
        var sessions = await _sessions.GetByMemberAsync(request.MemberId, aroundThatDay, cancellationToken);
        return sessions.FirstOrDefault(s => s.TookPlaceDuring(schedule));
    }

    private Task<int?> RemainingAsync(QuickLogSessionCommand request, CancellationToken cancellationToken) =>
        _packages.GetRemainingWithTrainerAsync(ParticipantsOf(request), cancellationToken);

    /// <summary>
    /// The id the session is saved under: the slot's own when the coach picked the time, so copies of
    /// one tap are one row. Old one-tap apps name no time; two of their taps in one quarter hour, more
    /// than <c>doubleTapWindow</c> apart, are two sessions and each gets a new id.
    /// </summary>
    public async Task<Guid> SessionIdAsync(
        QuickLogSessionCommand request, SessionSchedule schedule, CancellationToken cancellationToken)
    {
        if (!QuickLogSchedule.IsExplicit(request))
            return Guid.NewGuid();

        var participants = ParticipantsOf(request);
        var reversed = await _sessions.CountReversedQuickLogsAtAsync(participants, schedule, cancellationToken);
        return new QuickLogSlot(participants, schedule, reversed).SessionId();
    }

    internal static SessionParticipants ParticipantsOf(QuickLogSessionCommand request) =>
        new(request.GymId, request.TrainerId, request.MemberId);

    private async Task<Session?> FindAlreadyLoggedAsync(
        QuickLogSessionCommand request, SessionSchedule schedule, DateTime justLoggedSinceUtc, CancellationToken cancellationToken)
    {
        var justLogged = await _sessions.FindRecentQuickLogAsync(
            request.TrainerId, request.MemberId, justLoggedSinceUtc, cancellationToken);
        if (!QuickLogSchedule.IsExplicit(request))
            return justLogged;

        var sameSlot = await _sessions.FindQuickLogAtAsync(
            ParticipantsOf(request), schedule, cancellationToken);
        return sameSlot ?? RetryOf(justLogged, schedule);
    }

    /// <summary>
    /// The coach app always sends a start time, by default "now" rounded down to the quarter hour.
    /// When the first request was saved but the phone timed out, the retry can carry the next
    /// quarter hour: a different slot, which used to log a second session and take a second
    /// session off the package. A session this coach logged for this trainee moments ago (by the
    /// record's creation time) is that first request only when it starts within a quarter hour of the
    /// requested start, midnight included (23:45, retried as 00:00). Anything further apart is another
    /// session: a coach catching up in the evening logs the 10:00 and the 18:00 back to back.
    /// </summary>
    private static Session? RetryOf(Session? justLogged, SessionSchedule schedule) =>
        justLogged is not null && StartsWithinAQuarterHour(justLogged, schedule) ? justLogged : null;

    private static bool StartsWithinAQuarterHour(Session logged, SessionSchedule asked) =>
        (logged.ScheduledDate.ToDateTime(logged.ScheduledTime) - asked.Date.ToDateTime(asked.Time)).Duration() <= RetryStartDrift;
}
