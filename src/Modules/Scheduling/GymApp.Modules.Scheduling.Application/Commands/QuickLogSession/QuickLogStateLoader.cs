using GymApp.Common.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Modules.Scheduling.Application.Commands.QuickLogSession;

/// <summary>
/// What a quick-log decision needs: gym-local now, the requested slot, sessions left with the coach,
/// and the same session if it was already recorded.
/// </summary>
internal sealed record QuickLogState(DateTime NowLocal, SessionSchedule Schedule, int? Remaining, Session? Recent);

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
    /// when it is for the same calendar day and starts within a quarter hour of the picked start.
    /// With a picked time, the same slot always does.
    /// </param>
    public async Task<QuickLogState> LoadAsync(
        QuickLogSessionCommand request, TimeSpan doubleTapWindow, CancellationToken cancellationToken)
    {
        var nowUtc = _clock.UtcNow;
        var nowLocal = QuickLogSchedule.NowLocal(nowUtc);
        var schedule = QuickLogSchedule.Resolve(request, nowLocal);
        var remaining = await _packages.GetRemainingWithTrainerAsync(
            request.MemberId, request.TrainerId, request.GymId, cancellationToken);
        var recent = await FindAlreadyLoggedAsync(request, schedule, nowUtc - doubleTapWindow, cancellationToken);
        return new QuickLogState(nowLocal, schedule, remaining, recent);
    }

    private async Task<Session?> FindAlreadyLoggedAsync(
        QuickLogSessionCommand request, SessionSchedule schedule, DateTime justLoggedSinceUtc, CancellationToken cancellationToken)
    {
        var justLogged = await _sessions.FindRecentQuickLogAsync(
            request.TrainerId, request.MemberId, justLoggedSinceUtc, cancellationToken);
        if (!QuickLogSchedule.IsExplicit(request))
            return justLogged;

        var sameSlot = await _sessions.FindQuickLogAtAsync(
            new SessionParticipants(request.GymId, request.TrainerId, request.MemberId), schedule, cancellationToken);
        return sameSlot ?? RetryOf(justLogged, schedule);
    }

    /// <summary>
    /// The coach app always sends a start time, by default "now" rounded down to the quarter hour.
    /// When the first request was saved but the phone timed out, the retry can carry the next
    /// quarter hour: a different slot, which used to log a second session and take a second
    /// session off the package. A session this coach logged for this trainee moments ago (by the
    /// record's creation time) is that first request only when it is for the same calendar day and
    /// starts within a quarter hour of the requested start. Anything further apart is another
    /// session: a coach catching up in the evening logs the 10:00 and the 18:00 back to back.
    /// </summary>
    private static Session? RetryOf(Session? justLogged, SessionSchedule schedule) =>
        justLogged is not null && StartsWithinAQuarterHour(justLogged, schedule) ? justLogged : null;

    private static bool StartsWithinAQuarterHour(Session logged, SessionSchedule asked) =>
        logged.ScheduledDate == asked.Date
        && (logged.ScheduledTime.ToTimeSpan() - asked.Time.ToTimeSpan()).Duration() <= RetryStartDrift;
}
