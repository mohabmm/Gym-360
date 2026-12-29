import 'dart:math';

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

/// Whole days since the latest session with recorded exercises, and since the member last trained
/// with the coach, with or without them; null when there is none yet.
typedef DaysSince = ({int? latest, int? trained});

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

  /// The desk cancelled the rest of the last package: it did not finish, and there is nothing to renew.
  final bool restWasCancelled;

  final String? coachName;

  /// Opens the coach's page; null when only the membership names them.
  final String? coachId;

  /// Lifetime totals with the coach.
  final int totalSessions;
  final double tonnes;
  final WeeklyStreak streak;

  /// This week, starting on [firstWeekday]: how many coached sessions each day had.
  final List<int> weekSessions;
  final int todayIndex;

  final SessionSummaryModel? latestSession;
  final SessionHighlights? latestHighlights;

  final DaysSince daysSince;

  final NextSessionMilestone? nextMilestone;

  const JourneySnapshot({
    required this.stage,
    this.sessionsLeft = 0,
    this.sessionsTotal = 0,
    this.isTrial = false,
    this.isLow = false,
    this.renewPackageId,
    this.restWasCancelled = false,
    this.coachName,
    this.coachId,
    this.totalSessions = 0,
    this.tonnes = 0,
    this.streak = const WeeklyStreak(),
    this.weekSessions = const [0, 0, 0, 0, 0, 0, 0],
    this.todayIndex = 0,
    this.latestSession,
    this.latestHighlights,
    this.daysSince = const (latest: null, trained: null),
    this.nextMilestone,
  });

  /// [packages] is every package of the member, any status. [firstWeekday] is a [DateTime]
  /// weekday constant (Saturday in Arabic, Monday in English).
  factory JourneySnapshot.of({
    required CoachRecord recorded,
    required List<SessionPackageModel> packages,
    required DateTime now,
    int firstWeekday = DateTime.saturday,
    String? fallbackCoachName,
  }) {
    final balance = PackageBalance.of(packages);
    final trainedOn = recorded.trainedOn;
    final week = TrainingWeek(now, firstWeekday);
    return JourneySnapshot(
      stage: _stage(balance, hasHistory: recorded.sessions.isNotEmpty || balance.all.isNotEmpty),
      sessionsLeft: balance.left,
      sessionsTotal: balance.total,
      isTrial: balance.isTrial,
      isLow: balance.isLow,
      renewPackageId: balance.renewPackageId,
      restWasCancelled: balance.restWasCancelled,
      coachName: balance.coachName ?? _clean(fallbackCoachName),
      coachId: balance.coachId,
      totalSessions: recorded.sessions.length,
      tonnes: recorded.tonnes,
      streak: WeeklyStreak.ofDays(trainedOn, now),
      weekSessions: week.sessionsOf(recorded),
      todayIndex: week.todayIndex,
      latestSession: recorded.latest,
      latestHighlights: recorded.latestHighlights,
      daysSince: (latest: week.daysSince(recorded.latest?.date), trained: week.daysSince(trainedOn.lastOrNull)),
      nextMilestone: recorded.nextMilestone,
    );
  }

  /// The same reading once it is known how many sessions the coach logged as done, with or
  /// without their exercises. The board only holds the ones with exercises, so the count and the
  /// next milestone take the larger number: the one "My sessions" lists.
  JourneySnapshot countingAttended(int attended) {
    if (attended <= totalSessions) return this;
    return JourneySnapshot(
      stage: stage == JourneyStage.fresh ? JourneyStage.finished : stage,
      sessionsLeft: sessionsLeft,
      sessionsTotal: sessionsTotal,
      isTrial: isTrial,
      isLow: isLow,
      renewPackageId: renewPackageId,
      restWasCancelled: restWasCancelled,
      coachName: coachName,
      coachId: coachId,
      totalSessions: attended,
      tonnes: tonnes,
      streak: streak,
      weekSessions: weekSessions,
      todayIndex: todayIndex,
      latestSession: latestSession,
      latestHighlights: latestHighlights,
      daysSince: daysSince,
      nextMilestone: NextSessionMilestone.of(attended),
    );
  }

  static JourneyStage _stage(PackageBalance balance, {required bool hasHistory}) {
    if (balance.hasRunning) return JourneyStage.active;
    return hasHistory ? JourneyStage.finished : JourneyStage.fresh;
  }

  /// Sessions, not days: two in one day are two.
  int get sessionsThisWeek => weekSessions.fold(0, (sum, day) => sum + day);

  List<bool> get weekDays => [for (final day in weekSessions) day > 0];

  /// Share of the bought sessions still left (0–1), for the ring.
  double get leftFraction => sessionsTotal <= 0 ? 0 : (sessionsLeft / sessionsTotal).clamp(0, 1).toDouble();

  bool get hasHistory => totalSessions > 0;

  /// The journey's sessions left and coach, as one reading for the wording.
  SessionsLeft get balance => SessionsLeft(left: sessionsLeft, total: sessionsTotal, coach: coachName);
}

/// Sessions left out of those bought, and with which coach: the whole journey or one package.
class SessionsLeft {
  final int left;
  final int total;

  /// Null when no coach is named.
  final String? coach;

  const SessionsLeft({required this.left, required this.total, this.coach});

  factory SessionsLeft.ofPackage(SessionPackageModel p) =>
      SessionsLeft(left: p.remainingSessions, total: p.totalSessions, coach: _clean(p.trainerName));
}

String? _clean(String? s) => s == null || s.trim().isEmpty ? null : s.trim();

/// What the member's packages add up to: sessions left, whether it is time to renew, and with whom.
class PackageBalance {
  final List<SessionPackageModel> running;
  final List<SessionPackageModel> all;

  const PackageBalance._(this.running, this.all);

  factory PackageBalance.of(List<SessionPackageModel> packages) =>
      // One sold by mistake and cancelled before the first session never was the member's.
      PackageBalance._(packages.where(isRunning).toList(), packages.where((p) => !p.wasNeverUsed).toList());

  /// Active with sessions still to use.
  static bool isRunning(SessionPackageModel p) => p.status.toLowerCase() == 'active' && p.remainingSessions > 0;

  bool get hasRunning => running.isNotEmpty;
  int get left => running.fold(0, (sum, p) => sum + p.remainingSessions);
  int get total => running.fold(0, (sum, p) => sum + p.totalSessions);

  /// Every running package is a free trial.
  bool get isTrial => hasRunning && running.every((p) => p.isTrial);

  Iterable<SessionPackageModel> get _runningPaid => running.where((p) => !p.isTrial);

  /// Every running paid package is nearly used up (a trial is never "low": its own card offers).
  bool get isLow => _runningPaid.isNotEmpty && _runningPaid.every((p) => p.isRunningLow);

  /// The package a renew request is tied to: the low running one, else the last finished paid
  /// one. With several, the most recent: the member renews with the coach they train with now.
  SessionPackageModel? get renewPackage {
    if (isLow) return newestFirst(_runningPaid).first;
    if (hasRunning || restWasCancelled) return null;
    return _lastBought;
  }

  SessionPackageModel? get _lastBought => newestFirst(all.where((p) => !p.isTrial)).firstOrNull;

  bool get restWasCancelled => !hasRunning && (_lastBought?.isCancelled ?? false);

  String? get renewPackageId => renewPackage?.id;

  /// The coach of the newest running package, else of the one to renew, else of the newest ever.
  String? get coachName => _clean(_withCoach?.trainerName);

  String? get coachId => _clean(_withCoach?.trainerId);

  SessionPackageModel? get _withCoach =>
      [...newestFirst(running), if (renewPackage case final p?) p, ...newestFirst(all)]
          .where((p) => _clean(p.trainerName) != null)
          .firstOrNull;

  /// Bought with money: not the free trial, and it has a price.
  static bool isPaid(SessionPackageModel p) => !p.isTrial && (p.price > 0 || (p.totalPrice?.amount ?? 0) > 0);

  /// The trial stage is behind the member: they paid for a package at some point (running or
  /// long finished), or a package that is not a trial is active now.
  bool get trialStageOver => all.any((p) => isPaid(p) || (!p.isTrial && p.status.toLowerCase() == 'active'));

  /// The used-up free trial of a member who never went on to a package; null for everyone else.
  /// A member who bought a package and finished it renews: they are not at "trial ended" again.
  SessionPackageModel? get finishedTrial {
    if (trialStageOver) return null;
    return newestFirst(all.where((p) => p.isTrial && p.status.toLowerCase() == 'exhausted')).firstOrNull;
  }

  /// Most recently assigned first. The server lists finished packages oldest first; packages
  /// without a date keep the order they came in, after the dated ones.
  static List<SessionPackageModel> newestFirst(Iterable<SessionPackageModel> packages) {
    final numbered = packages.indexed.toList()
      ..sort((a, b) {
        final byDate = _assigned(b.$2).compareTo(_assigned(a.$2));
        return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
      });
    return [for (final entry in numbered) entry.$2];
  }

  static DateTime _assigned(SessionPackageModel p) =>
      p.assignedAt ?? p.createdAt ?? p.startDate ?? DateTime.fromMillisecondsSinceEpoch(0);
}

/// This week as seven days from the week's first day, with the sessions logged on each.
class TrainingWeek {
  final DateTime today;
  final int todayIndex;

  TrainingWeek(DateTime now, int firstWeekday)
      : today = now.startOfDay,
        todayIndex = (now.weekday - firstWeekday) % 7;

  /// The board leaves out sessions without exercises and [CoachRecord.attendedOn] may still be on its
  /// way, so each day takes the larger of the two counts.
  List<int> sessionsOf(CoachRecord recorded) {
    final (board, attended) = (_perDay(recorded.sessions.map((s) => s.date)), _perDay(recorded.attendedOn));
    return [for (var i = 0; i < 7; i++) max(board[i], attended[i])];
  }

  List<int> _perDay(Iterable<DateTime> sessions) {
    final start = today.daysBefore(todayIndex);
    final days = List.filled(7, 0);
    for (final offset in sessions.map((date) => date.calendarDaysSince(start))) {
      if (offset >= 0 && offset < 7) days[offset]++;
    }
    return days;
  }

  /// Whole days from [date] to today, never negative; null without a date.
  int? daysSince(DateTime? date) {
    if (date == null) return null;
    final days = today.calendarDaysSince(date);
    return days < 0 ? 0 : days;
  }
}

/// What the coach recorded, added up; all zeros and nulls when there is nothing yet.
class CoachRecord {
  final ExerciseProgressModel? board;

  /// When the sessions logged as done were, also those without recorded exercises, which the
  /// board leaves out.
  final Iterable<DateTime> attendedOn;

  const CoachRecord({this.board, this.attendedOn = const []});

  /// Every time the member trained with the coach, oldest first; a session on the board and in
  /// [attendedOn] is there twice.
  List<DateTime> get trainedOn => [...sessions.map((s) => s.date), ...attendedOn]..sort();

  List<SessionSummaryModel> get sessions => board?.sessions ?? const [];

  double get tonnes => board == null ? 0 : Milestone.totalsOf(board!).tonnes;

  SessionSummaryModel? get latest => board?.latestSession;

  SessionHighlights? get latestHighlights {
    final session = latest;
    return session == null ? null : SessionHighlights.of(board!, session);
  }

  /// Null before the first session and past the last step.
  NextSessionMilestone? get nextMilestone => sessions.isEmpty ? null : NextSessionMilestone.of(sessions.length);
}
