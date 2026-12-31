using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Modules.Scheduling.Application.Queries.GetExerciseProgress;

/// <summary>
/// pt.exercise_progress: builds the member's board from their completed, logged sessions
/// (oldest first). Pure, so every rule is unit-tested without a database.
/// </summary>
internal static class ExerciseProgressCalculator
{
    private static readonly IReadOnlyDictionary<Guid, IReadOnlyList<string>> NoMuscleGroups =
        new Dictionary<Guid, IReadOnlyList<string>>();

    public static ExerciseProgressDto Build(
        IReadOnlyList<Session> sessions,
        PtProgressScope scope,
        IReadOnlyDictionary<Guid, IReadOnlyList<string>>? muscleGroups = null,
        IReadOnlyList<AttendedSession>? attended = null)
    {
        muscleGroups ??= NoMuscleGroups;
        attended ??= sessions.Select(s => new AttendedSession(s.Id, s.ScheduledDate)).ToList();
        var numbers = attended.Select((s, i) => (s.Id, Number: i + 1)).ToDictionary(s => s.Id, s => s.Number);
        var numbered = sessions
            .Select((s, i) => new ProgressSession(s, numbers.GetValueOrDefault(s.Id, i + 1), scope.TrialSessionIds.Contains(s.Id)))
            .ToList();

        var same = ExerciseIdentity.Of(sessions.SelectMany(s => s.ExerciseLogs));

        var exercises = numbered
            .SelectMany(ps => ps.Session.ExerciseLogs.OrderBy(l => l.OrderIndex).Select(log => (Key: same.KeyOf(log), Log: log, Session: ps)))
            .GroupBy(x => x.Key)
            .Select(g => ToHistory(g.Key, g.Select(x => (x.Log, x.Session)).ToList(), muscleGroups))
            .OrderBy(h => h.Entries[0].SessionNumber)
            .ToList();

        return new ExerciseProgressDto(Summarize(numbered, scope, attended), Days(numbered, same), exercises, numbered.Select(ps => ToSummary(ps, same)).ToList());
    }

    /// <summary>Library exercise ids across the sessions, for the muscle-group lookup.</summary>
    internal static IReadOnlyCollection<Guid> ExerciseIdsOf(IEnumerable<Session> sessions) =>
        sessions.SelectMany(s => s.ExerciseLogs)
            .Where(l => l.ExerciseId.HasValue)
            .Select(l => l.ExerciseId!.Value)
            .ToHashSet();

    private static ExerciseHistoryDto ToHistory(
        string key,
        List<(SessionExerciseLog Log, ProgressSession Session)> rows,
        IReadOnlyDictionary<Guid, IReadOnlyList<string>> muscleGroups)
    {
        var entries = ExerciseTrendCalculator.FlagEachSession(
            rows.Select(r => ExerciseEntryFactory.Create(r.Log, r.Session)).ToList());
        var latest = rows[^1].Log;

        return new ExerciseHistoryDto(
            key,
            latest.ExerciseName,
            latest.ExerciseNameAr,
            entries,
            ExerciseTrendCalculator.Calculate(entries),
            NextTarget(entries),
            MusclesOf(rows, muscleGroups));
    }

    // Set on any of the exercise's rows in the last session: the warm-up's has none.
    private static ExerciseTarget? NextTarget(IReadOnlyList<ExerciseEntryDto> entries) =>
        entries.Where(e => e.SessionId == entries[^1].SessionId).Select(e => e.Target).LastOrDefault(t => t is { IsEmpty: false })
        ?? entries[^1].Target;

    // The latest log that points at the library decides; free-text exercises have none.
    private static IReadOnlyList<string> MusclesOf(
        List<(SessionExerciseLog Log, ProgressSession Session)> rows,
        IReadOnlyDictionary<Guid, IReadOnlyList<string>> muscleGroups)
    {
        var exerciseId = rows.Select(r => r.Log.ExerciseId).LastOrDefault(id => id.HasValue);
        return exerciseId is { } id && muscleGroups.TryGetValue(id, out var muscles)
            ? muscles
            : Array.Empty<string>();
    }

    private static SessionSummaryDto ToSummary(ProgressSession ps, ExerciseIdentity same) =>
        new(
            ps.Session.Id,
            ps.Number,
            ps.Session.ScheduledDate,
            ps.Session.DayLabel,
            ps.IsTrial,
            ps.Session.ExerciseLogs.OrderBy(l => l.OrderIndex).Select(same.KeyOf).Distinct().ToList(),
            ToRecap(ps.Session),
            ps.Session.DurationMinutes);

    /// <summary>
    /// What the coach told the client: the full recap, or else the note written while recording the session.
    /// The recap screen belongs to booked sessions, so in most gyms the note is all there is.
    /// </summary>
    private static SessionCoachRecapDto? ToRecap(Session session) => session switch
    {
        { TrainerLog: { } log } => new(log.Feedback, log.NextSessionFocus, log.ClientEffortRating),
        { IsQuickLog: true, Focus: { } note } => new(note, NextSessionFocus: null, EffortRating: 0),
        _ => null,
    };

    private static IReadOnlyList<TrainingDayDto> Days(IReadOnlyList<ProgressSession> sessions, ExerciseIdentity same) =>
        sessions
            .GroupBy(ps => ps.Session.DayLabel)
            .Select(g => new TrainingDayDto(
                g.Key,
                g.Count(),
                g.Max(ps => ps.Session.ScheduledDate),
                ExerciseKeysLatestFirst(g.ToList(), same)))
            .ToList();

    // Exercises of the day as last trained, then any older ones not done that time.
    private static IReadOnlyList<string> ExerciseKeysLatestFirst(List<ProgressSession> daySessions, ExerciseIdentity same) =>
        daySessions
            .AsEnumerable()
            .Reverse()
            .SelectMany(ps => ps.Session.ExerciseLogs.OrderBy(l => l.OrderIndex).Select(same.KeyOf))
            .Distinct()
            .ToList();

    private static ExerciseProgressSummaryDto Summarize(
        IReadOnlyList<ProgressSession> sessions,
        PtProgressScope scope,
        IReadOnlyList<AttendedSession> attended) =>
        new(
            sessions.Count,
            scope.TrialSessionIds.Count,
            scope.TrialSessionsTotal,
            scope.HasPaidPackage,
            !scope.HasPaidPackage,
            attended.Count == 0 ? null : attended[0].Date,
            attended.Count == 0 ? null : attended[^1].Date);
}
