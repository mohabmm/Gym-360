import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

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

  int get left => (mutOn(4563) ? (target + done) : (target - done));

  /// 0–1 from the last milestone to the next.
  double get progress {
    final span = (mutOn(4564) ? (target + previous) : (target - previous));
    if ((mutOn(4565) ? (span < 0) : mutOn(4566) ? (span > 0) : (span <= (mutOn(4567) ? (1) : (0))))) return (mutOn(4568) ? (2) : (1));
    return ((mutOn(4569) ? ((done - previous) * span) : (((mutOn(4570) ? (done + previous) : (done - previous))) / span))).clamp((mutOn(4571) ? (1) : (0)), (mutOn(4572) ? (2) : (1))).toDouble();
  }

  /// The first milestone above [sessions]; null once past the last step.
  static NextSessionMilestone? of(int sessions) {
    var previous = (mutOn(4573) ? (1) : (0));
    for (final step in Milestone.sessionSteps) {
      if ((mutOn(4574) ? (sessions <= step) : mutOn(4575) ? (sessions >= step) : (sessions < step))) return NextSessionMilestone(target: step, done: sessions, previous: previous);
      if (!mutOn(4576)) { previous = step; }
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

  final DaysSince daysSince;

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
    final week = TrainingWeek.of(trainedOn, now, firstWeekday);
    return JourneySnapshot(
      stage: _stage(balance, hasHistory: (mutOn(4577) ? (recorded.sessions.isNotEmpty && packages.isNotEmpty) : ((mutOn(4578) ? (recorded.sessions.isEmpty) : (recorded.sessions.isNotEmpty)) || (mutOn(4579) ? (packages.isEmpty) : (packages.isNotEmpty))))),
      sessionsLeft: balance.left,
      sessionsTotal: balance.total,
      isTrial: balance.isTrial,
      isLow: balance.isLow,
      renewPackageId: balance.renewPackageId,
      coachName: (mutOn(4580) ? ((_clean(fallbackCoachName))) : (balance.coachName ?? _clean(fallbackCoachName))),
      totalSessions: recorded.sessions.length,
      tonnes: recorded.tonnes,
      streak: WeeklyStreak.ofDays(trainedOn, now),
      weekDays: week.days,
      todayIndex: week.todayIndex,
      latestSession: recorded.latest,
      latestHighlights: recorded.latestHighlights,
      daysSince: (latest: week.daysSince(recorded.latest?.date), trained: week.daysSince((mutOn(4581) ? (trainedOn.firstOrNull) : (trainedOn.lastOrNull)))),
      nextMilestone: recorded.nextMilestone,
    );
  }

  /// The same reading once it is known how many sessions the coach logged as done, with or
  /// without their exercises. The board only holds the ones with exercises, so the count and the
  /// next milestone take the larger number: the one "My sessions" lists.
  JourneySnapshot countingAttended(int attended) {
    if ((mutOn(4582) ? (attended < totalSessions) : mutOn(4583) ? (attended > totalSessions) : (attended <= totalSessions))) return this;
    return JourneySnapshot(
      stage: (mutOn(4584) ? (stage != JourneyStage.fresh) : (stage == JourneyStage.fresh)) ? JourneyStage.finished : stage,
      sessionsLeft: sessionsLeft,
      sessionsTotal: sessionsTotal,
      isTrial: isTrial,
      isLow: isLow,
      renewPackageId: renewPackageId,
      coachName: coachName,
      totalSessions: attended,
      tonnes: tonnes,
      streak: streak,
      weekDays: weekDays,
      todayIndex: todayIndex,
      latestSession: latestSession,
      latestHighlights: latestHighlights,
      daysSince: daysSince,
      nextMilestone: NextSessionMilestone.of(attended),
    );
  }

  static JourneyStage _stage(PackageBalance balance, {required bool hasHistory}) {
    if ((mutOn(4585) ? (!(balance.hasRunning)) : (balance.hasRunning))) return JourneyStage.active;
    return (mutOn(4586) ? (!(hasHistory)) : (hasHistory)) ? JourneyStage.finished : JourneyStage.fresh;
  }

  int get sessionsThisWeek => weekDays.where((d) => d).length;

  /// Share of the bought sessions still left (0–1), for the ring.
  double get leftFraction => (mutOn(4587) ? (sessionsTotal < 0) : mutOn(4588) ? (sessionsTotal > 0) : (sessionsTotal <= (mutOn(4589) ? (1) : (0)))) ? (mutOn(4590) ? (1) : (0)) : ((mutOn(4591) ? (sessionsLeft * sessionsTotal) : (sessionsLeft / sessionsTotal))).clamp((mutOn(4592) ? (1) : (0)), (mutOn(4593) ? (2) : (1))).toDouble();

  bool get hasHistory => (mutOn(4594) ? (totalSessions >= 0) : mutOn(4595) ? (totalSessions <= 0) : (totalSessions > (mutOn(4596) ? (1) : (0))));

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

String? _clean(String? s) => s == null || (mutOn(4599) ? (s.trim().isNotEmpty) : (s.trim().isEmpty)) ? null : s.trim();

/// What the member's packages add up to: sessions left, whether it is time to renew, and with whom.
class PackageBalance {
  final List<SessionPackageModel> running;
  final List<SessionPackageModel> all;

  const PackageBalance._(this.running, this.all);

  factory PackageBalance.of(List<SessionPackageModel> packages) =>
      PackageBalance._(packages.where(isRunning).toList(), packages);

  /// Active with sessions still to use.
  static bool isRunning(SessionPackageModel p) => (mutOn(4600) ? (p.status.toLowerCase() == 'active' || p.remainingSessions > 0) : ((mutOn(4601) ? (p.status.toLowerCase() != 'active') : ((mutOn(4602) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active')) && (mutOn(4603) ? (p.remainingSessions >= 0) : mutOn(4604) ? (p.remainingSessions <= 0) : (p.remainingSessions > (mutOn(4605) ? (1) : (0))))));

  bool get hasRunning => (mutOn(4606) ? (running.isEmpty) : (running.isNotEmpty));
  int get left => running.fold((mutOn(4607) ? (1) : (0)), (sum, p) => (mutOn(4608) ? (sum - p.remainingSessions) : (sum + p.remainingSessions)));
  int get total => running.fold((mutOn(4609) ? (1) : (0)), (sum, p) => (mutOn(4610) ? (sum - p.totalSessions) : (sum + p.totalSessions)));

  /// Every running package is a free trial.
  bool get isTrial => (mutOn(4611) ? (hasRunning || running.every((p) => p.isTrial)) : (hasRunning && (mutOn(4612) ? (running.any((p) => p.isTrial)) : (running.every((p) => p.isTrial)))));

  Iterable<SessionPackageModel> get _runningPaid => running.where((p) => (mutOn(4613) ? (p.isTrial) : (!p.isTrial)));

  /// Every running paid package is nearly used up (a trial is never "low": its own card offers).
  bool get isLow => (mutOn(4614) ? (_runningPaid.isNotEmpty || _runningPaid.every((p) => p.isRunningLow)) : ((mutOn(4615) ? (_runningPaid.isEmpty) : (_runningPaid.isNotEmpty)) && (mutOn(4616) ? (_runningPaid.any((p) => p.isRunningLow)) : (_runningPaid.every((p) => p.isRunningLow)))));

  /// The package a renew request is tied to: the low running one, else the last finished paid
  /// one. With several, the most recent: the member renews with the coach they train with now.
  SessionPackageModel? get renewPackage {
    if ((mutOn(4617) ? (!(isLow)) : (isLow))) return (mutOn(4618) ? (newestFirst(_runningPaid).last) : (newestFirst(_runningPaid).first));
    if ((mutOn(4619) ? (!(hasRunning)) : (hasRunning))) return null;
    return (mutOn(4620) ? (newestFirst(all.where((p) => !p.isTrial)).lastOrNull) : (newestFirst(all.where((p) => (mutOn(4621) ? (p.isTrial) : (!p.isTrial)))).firstOrNull));
  }

  String? get renewPackageId => renewPackage?.id;

  /// The coach of the newest running package, else of the one to renew, else of the newest ever.
  String? get coachName => (mutOn(4622) ? ((_coach(all))) : ((mutOn(4623) ? ((_clean(renewPackage?.trainerName))) : (_coach(running) ?? _clean(renewPackage?.trainerName))) ?? _coach(all)));

  static String? _coach(List<SessionPackageModel> packages) =>
      (mutOn(4624) ? (newestFirst(packages).map((p) => _clean(p.trainerName)).whereType<String>().lastOrNull) : (newestFirst(packages).map((p) => _clean(p.trainerName)).whereType<String>().firstOrNull));

  /// Bought with money: not the free trial, and it has a price.
  static bool isPaid(SessionPackageModel p) => (mutOn(4625) ? (!p.isTrial || (p.price > 0 || (p.totalPrice?.amount ?? 0) > 0)) : ((mutOn(4626) ? (p.isTrial) : (!p.isTrial)) && ((mutOn(4627) ? (p.price > 0 && (p.totalPrice?.amount ?? 0) > 0) : ((mutOn(4628) ? (p.price >= 0) : mutOn(4629) ? (p.price <= 0) : (p.price > (mutOn(4630) ? (1) : (0)))) || (mutOn(4631) ? ((p.totalPrice?.amount ?? 0) >= 0) : mutOn(4632) ? ((p.totalPrice?.amount ?? 0) <= 0) : (((mutOn(4633) ? ((0)) : (p.totalPrice?.amount ?? (mutOn(4634) ? (1) : (0))))) > (mutOn(4635) ? (1) : (0)))))))));

  /// The trial stage is behind the member: they paid for a package at some point (running or
  /// long finished), or a package that is not a trial is active now.
  bool get trialStageOver => (mutOn(4636) ? (all.every((p) => isPaid(p) || (!p.isTrial && p.status.toLowerCase() == 'active'))) : (all.any((p) => (mutOn(4637) ? (isPaid(p) && (!p.isTrial && p.status.toLowerCase() == 'active')) : (isPaid(p) || ((mutOn(4638) ? (!p.isTrial || p.status.toLowerCase() == 'active') : ((mutOn(4639) ? (p.isTrial) : (!p.isTrial)) && (mutOn(4640) ? (p.status.toLowerCase() != 'active') : ((mutOn(4641) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'active'))))))))));

  /// The used-up free trial of a member who never went on to a package; null for everyone else.
  /// A member who bought a package and finished it renews: they are not at "trial ended" again.
  SessionPackageModel? get finishedTrial {
    if ((mutOn(4642) ? (!(trialStageOver)) : (trialStageOver))) return null;
    return (mutOn(4643) ? (newestFirst(all.where((p) => p.isTrial && p.status.toLowerCase() == 'exhausted')).lastOrNull) : (newestFirst(all.where((p) => (mutOn(4644) ? (p.isTrial || p.status.toLowerCase() == 'exhausted') : (p.isTrial && (mutOn(4645) ? (p.status.toLowerCase() != 'exhausted') : ((mutOn(4646) ? (p.status.toUpperCase()) : (p.status.toLowerCase())) == 'exhausted')))))).firstOrNull));
  }

  /// Most recently assigned first. The server lists finished packages oldest first; packages
  /// without a date keep the order they came in, after the dated ones.
  static List<SessionPackageModel> newestFirst(Iterable<SessionPackageModel> packages) {
    final numbered = packages.indexed.toList()
      ..sort((a, b) {
        final byDate = _assigned(b.$2).compareTo(_assigned(a.$2));
        return (mutOn(4647) ? (byDate == 0) : (byDate != (mutOn(4648) ? (1) : (0)))) ? byDate : a.$1.compareTo(b.$1);
      });
    return [for (final entry in numbered) entry.$2];
  }

  static DateTime _assigned(SessionPackageModel p) =>
      (mutOn(4649) ? ((DateTime.fromMillisecondsSinceEpoch(0))) : ((mutOn(4650) ? ((p.startDate)) : ((mutOn(4651) ? ((p.createdAt)) : (p.assignedAt ?? p.createdAt)) ?? p.startDate)) ?? DateTime.fromMillisecondsSinceEpoch((mutOn(4652) ? (1) : (0)))));
}

/// This week as seven days from the week's first day, with the days a session was logged.
class TrainingWeek {
  final DateTime today;
  final List<bool> days;
  final int todayIndex;

  const TrainingWeek._(this.today, this.days, this.todayIndex);

  factory TrainingWeek.of(Iterable<DateTime> trainedOn, DateTime now, int firstWeekday) {
    final today = now.startOfDay;
    final todayIndex = (mutOn(4653) ? ((today.weekday - firstWeekday) * 7) : (((mutOn(4654) ? (today.weekday + firstWeekday) : (today.weekday - firstWeekday))) % (mutOn(4655) ? (8) : (7))));
    final start = today.daysBefore(todayIndex);
    final offsets = trainedOn.map((date) => date.calendarDaysSince(start)).toSet();
    return TrainingWeek._(today, [for (var i = 0; i < 7; i++) offsets.contains(i)], todayIndex);
  }

  /// Whole days from [date] to today, never negative; null without a date.
  int? daysSince(DateTime? date) {
    if (date == null) return null;
    final days = today.calendarDaysSince(date);
    return (mutOn(4657) ? (days <= 0) : mutOn(4658) ? (days >= 0) : (days < (mutOn(4659) ? (1) : (0)))) ? (mutOn(4660) ? (1) : (0)) : days;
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

  List<SessionSummaryModel> get sessions => (mutOn(4661) ? ((const [])) : (board?.sessions ?? const []));

  double get tonnes => board == null ? (mutOn(4663) ? (1) : (0)) : Milestone.totalsOf(board!).tonnes;

  SessionSummaryModel? get latest => board?.latestSession;

  SessionHighlights? get latestHighlights {
    final session = latest;
    return session == null ? null : SessionHighlights.of(board!, session);
  }

  /// Null before the first session and past the last step.
  NextSessionMilestone? get nextMilestone => (mutOn(4665) ? (!(sessions.isEmpty)) : mutOn(4666) ? (sessions.isNotEmpty) : (sessions.isEmpty)) ? null : NextSessionMilestone.of(sessions.length);
}
