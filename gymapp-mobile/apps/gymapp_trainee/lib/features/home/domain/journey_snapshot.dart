import 'package:gymapp_core/gymapp_core.dart';

/// Where the member stands with their coach, for the home screen's journey card.
enum JourneyStage {
  /// The desk has not assigned a package yet and nothing was ever logged.
  fresh,

  /// At least one active package with sessions left.
  active,

  /// Trained before, but no active package now: the moment to renew.
  finished,
}

/// The next round number of coached sessions and how close the member is.
class NextSessionMilestone {
  final int target;
  final int done;

  /// The milestone before [target] (0 before the first one), so the bar fills between the two.
  final int previous;

  const NextSessionMilestone({required this.target, required this.done, this.previous = 0});

  int get left => target - done;

  /// 0–1 from the last milestone to the next.
  double get progress {
    final span = target - previous;
    if (span <= 0) return 1;
    return ((done - previous) / span).clamp(0, 1).toDouble();
  }

  /// The first milestone above [sessions]; null once past the last step.
  static NextSessionMilestone? of(int sessions) {
    var previous = 0;
    for (final step in Milestone.sessionSteps) {
      if (sessions < step) return NextSessionMilestone(target: step, done: sessions, previous: previous);
      previous = step;
    }
    return null;
  }
}

/// Everything the home journey card shows, worked out on the phone from what the coach and the
/// desk recorded. Pure, so it is unit-tested. Read-only by design: the member never logs here.
class JourneySnapshot {
  final JourneyStage stage;

  /// Sessions left / bought across the active packages (0 when none is active).
  final int sessionsLeft;
  final int sessionsTotal;

  /// Every active package is a free trial.
  final bool isTrial;

  /// A paid package with 3 or fewer sessions left: time to talk about renewing.
  final bool isLow;

  /// The package a renew request is tied to: the low active one, else the last finished paid one.
  final String? renewPackageId;

  final String? coachName;

  /// Lifetime totals with the coach.
  final int totalSessions;
  final double tonnes;
  final WeeklyStreak streak;

  /// This week, starting on [firstWeekday]: which days had a coached session.
  final List<bool> weekDays;
  final int todayIndex;

  final SessionSummaryModel? latestSession;
  final SessionHighlights? latestHighlights;

  /// Whole days since the latest session; null when none was logged.
  final int? daysSinceLatest;

  final NextSessionMilestone? nextMilestone;

  const JourneySnapshot({
    required this.stage,
    this.sessionsLeft = 0,
    this.sessionsTotal = 0,
    this.isTrial = false,
    this.isLow = false,
    this.renewPackageId,
    this.coachName,
    this.totalSessions = 0,
    this.tonnes = 0,
    this.streak = const WeeklyStreak(),
    this.weekDays = const [false, false, false, false, false, false, false],
    this.todayIndex = 0,
    this.latestSession,
    this.latestHighlights,
    this.daysSinceLatest,
    this.nextMilestone,
  });

  /// [packages] is every package of the member, any status. [firstWeekday] is a [DateTime]
  /// weekday constant (Saturday in Arabic, Monday in English).
  factory JourneySnapshot.of({
    required ExerciseProgressModel? board,
    required List<SessionPackageModel> packages,
    required DateTime now,
    int firstWeekday = DateTime.saturday,
    String? fallbackCoachName,
  }) {
    final active = packages.where((p) => _isActive(p) && p.remainingSessions > 0).toList();
    final left = active.fold<int>(0, (sum, p) => sum + p.remainingSessions);
    final total = active.fold<int>(0, (sum, p) => sum + p.totalSessions);
    final lowPaid = active.where((p) => !p.isTrial && p.remainingSessions <= 3).firstOrNull;
    final lastPaid = packages.where((p) => !p.isTrial && !_isActive(p)).firstOrNull ??
        packages.where((p) => !p.isTrial).firstOrNull;
    final onlyPaidLeftIsLow = lowPaid != null && active.where((p) => !p.isTrial).every((p) => p.remainingSessions <= 3);

    final sessions = board?.sessions ?? const <SessionSummaryModel>[];
    final latest = board?.latestSession;
    final stage = active.isNotEmpty
        ? JourneyStage.active
        : (sessions.isNotEmpty || packages.isNotEmpty ? JourneyStage.finished : JourneyStage.fresh);

    final today = DateTime(now.year, now.month, now.day);
    final todayIndex = (today.weekday - firstWeekday + 7) % 7;
    final weekStart = today.subtract(Duration(days: todayIndex));
    final week = List<bool>.filled(7, false);
    for (final s in sessions) {
      final day = DateTime(s.date.year, s.date.month, s.date.day);
      final offset = day.difference(weekStart).inDays;
      if (offset >= 0 && offset < 7) week[offset] = true;
    }

    final totals = board == null ? (sessions: 0, tonnes: 0.0) : Milestone.totalsOf(board);
    return JourneySnapshot(
      stage: stage,
      sessionsLeft: left,
      sessionsTotal: total,
      isTrial: active.isNotEmpty && active.every((p) => p.isTrial),
      isLow: onlyPaidLeftIsLow,
      renewPackageId: active.isEmpty ? lastPaid?.id : (onlyPaidLeftIsLow ? lowPaid.id : null),
      coachName: _coach(active) ?? _coach(packages) ?? _clean(fallbackCoachName),
      totalSessions: totals.sessions,
      tonnes: totals.tonnes,
      streak: board == null ? const WeeklyStreak() : WeeklyStreak.of(board, now),
      weekDays: week,
      todayIndex: todayIndex,
      latestSession: latest,
      latestHighlights: board == null || latest == null ? null : SessionHighlights.of(board, latest),
      daysSinceLatest: latest == null
          ? null
          : today.difference(DateTime(latest.date.year, latest.date.month, latest.date.day)).inDays.clamp(0, 100000).toInt(),
      nextMilestone: sessions.isEmpty ? null : NextSessionMilestone.of(sessions.length),
    );
  }

  int get sessionsThisWeek => weekDays.where((d) => d).length;

  /// Share of the bought sessions still left (0–1), for the ring.
  double get leftFraction => sessionsTotal <= 0 ? 0 : (sessionsLeft / sessionsTotal).clamp(0, 1).toDouble();

  bool get hasHistory => totalSessions > 0;

  static bool _isActive(SessionPackageModel p) => p.status.toLowerCase() == 'active';

  static String? _coach(List<SessionPackageModel> packages) =>
      packages.map((p) => _clean(p.trainerName)).whereType<String>().firstOrNull;

  static String? _clean(String? s) => s == null || s.trim().isEmpty ? null : s.trim();
}
