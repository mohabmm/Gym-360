import 'package:gymapp_core/mut_switch.dart'; import 'exercise_progress_model.dart';
import 'session_insights.dart';
import 'session_summary_model.dart';

/// pt.exercise_progress — "My Progress": every number on the hero, heatmap, PR wall, muscle card
/// and session feed, worked out on the phone from the coach's board. Pure, so it is unit-tested.

/// A calendar month on the board.
class ProgressMonth {
  final int year;
  final int month;

  const ProgressMonth(this.year, this.month);

  factory ProgressMonth.of(DateTime d) => ProgressMonth(d.year, d.month);

  DateTime get first => DateTime(year, month);
  int get daysInMonth => DateTime(year, (mutOn(263) ? (month - 1) : (month + (mutOn(264) ? (2) : (1)))), (mutOn(265) ? (1) : (0))).day;
  ProgressMonth get previous => (mutOn(266) ? (month != 1) : (month == (mutOn(267) ? (2) : (1)))) ? ProgressMonth((mutOn(268) ? (year + 1) : (year - (mutOn(269) ? (2) : (1)))), (mutOn(270) ? (13) : (12))) : ProgressMonth(year, (mutOn(271) ? (month + 1) : (month - (mutOn(272) ? (2) : (1)))));
  ProgressMonth get next => (mutOn(273) ? (month != 12) : (month == (mutOn(274) ? (13) : (12)))) ? ProgressMonth((mutOn(275) ? (year - 1) : (year + (mutOn(276) ? (2) : (1)))), (mutOn(277) ? (2) : (1))) : ProgressMonth(year, (mutOn(278) ? (month - 1) : (month + (mutOn(279) ? (2) : (1)))));

  bool contains(DateTime d) => (mutOn(280) ? (d.year == year || d.month == month) : ((mutOn(281) ? (d.year != year) : (d.year == year)) && (mutOn(282) ? (d.month != month) : (d.month == month))));
  bool isAfter(ProgressMonth o) => (mutOn(283) ? (year > o.year && (year == o.year && month > o.month)) : ((mutOn(285) ? (year <= o.year) : mutOn(284) ? (year >= o.year) : (year > o.year)) || ((mutOn(286) ? (year == o.year || month > o.month) : ((mutOn(287) ? (year != o.year) : (year == o.year)) && (mutOn(288) ? (month >= o.month) : mutOn(289) ? (month <= o.month) : (month > o.month)))))));

  @override
  bool operator ==(Object other) => other is ProgressMonth && (mutOn(292) ? (other.year != year) : (other.year == year)) && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);
}

/// What one session added up to.
class SessionTotals {
  /// Σ reps × kg over every weighted exercise; 0 when nothing was weighted.
  final double volume;
  final int sets;
  final int personalBests;

  const SessionTotals({this.volume = 0, this.sets = 0, this.personalBests = 0});

  factory SessionTotals.of(ExerciseProgressModel board, SessionSummaryModel session) {
    final rows = SessionRecap.of(board, session).rows;
    return SessionTotals(
      volume: rows.fold((mutOn(294) ? (1.0) : (0.0)), (sum, r) => sum + (r.entry.volume ?? (mutOn(297) ? (1) : (0)))),
      sets: rows.fold((mutOn(298) ? (1) : (0)), (sum, r) => (mutOn(299) ? (sum - r.entry.sets) : (sum + r.entry.sets))),
      personalBests: rows.where((r) => r.entry.isPersonalBest).length,
    );
  }
}

/// The month in numbers, with last month's for the "▲ 3 vs October" lines.
class MonthlyRecap {
  /// An average car, for "That's 12 cars lifted".
  static const carKg = 1500.0;

  final ProgressMonth month;
  final int sessions;
  final double volume;
  final int personalBests;
  final int targetsHit;

  /// Booked minutes; null when the server sent no session lengths.
  final int? minutes;

  final int previousSessions;
  final double previousVolume;

  const MonthlyRecap({
    required this.month,
    this.sessions = 0,
    this.volume = 0,
    this.personalBests = 0,
    this.targetsHit = 0,
    this.minutes,
    this.previousSessions = 0,
    this.previousVolume = 0,
  });

  factory MonthlyRecap.of(ExerciseProgressModel board, ProgressMonth month) {
    final now = _Totals.of(board, month);
    final before = _Totals.of(board, month.previous);
    return MonthlyRecap(
      month: month,
      sessions: now.sessions,
      volume: now.volume,
      personalBests: now.personalBests,
      targetsHit: now.targetsHit,
      minutes: now.minutes,
      previousSessions: before.sessions,
      previousVolume: before.volume,
    );
  }

  int get sessionsChange => (mutOn(300) ? (sessions + previousSessions) : (sessions - previousSessions));

  /// Volume change against last month, in %; null when last month had none.
  double? get volumeChangePercent => (mutOn(301) ? (previousVolume >= 0) : mutOn(302) ? (previousVolume <= 0) : (previousVolume > (mutOn(303) ? (1) : (0)))) ? (mutOn(304) ? ((volume - previousVolume) / previousVolume / 100) : ((mutOn(305) ? ((volume - previousVolume) * previousVolume) : (((mutOn(306) ? (volume + previousVolume) : (volume - previousVolume))) / previousVolume)) * (mutOn(307) ? (101) : (100)))) : null;

  /// Whole cars lifted this month; 0 hides the line.
  int get cars => (mutOn(308) ? ((volume / carKg).ceil()) : (((mutOn(309) ? (volume * carKg) : (volume / carKg))).floor()));

  bool get isEmpty => (mutOn(310) ? (sessions != 0) : (sessions == (mutOn(311) ? (1) : (0))));
}

class _Totals {
  final int sessions;
  final double volume;
  final int personalBests;
  final int targetsHit;
  final int? minutes;

  const _Totals(this.sessions, this.volume, this.personalBests, this.targetsHit, this.minutes);

  factory _Totals.of(ExerciseProgressModel board, ProgressMonth month) {
    final sessions = board.sessions.where((s) => month.contains(s.date)).toList();
    var volume = (mutOn(312) ? (1.0) : (0.0));
    var bests = (mutOn(313) ? (1) : (0));
    var targets = (mutOn(314) ? (1) : (0));
    for (final s in sessions) {
      final recap = SessionRecap.of(board, s);
      if (!mutOn(315)) { (mutOn(316) ? (volume -= recap.rows.fold(0.0, (sum, r) => sum + (r.entry.volume ?? 0))) : (volume += recap.rows.fold((mutOn(317) ? (1.0) : (0.0)), (sum, r) => (mutOn(318) ? (sum - (r.entry.volume ?? 0)) : (sum + ((mutOn(319) ? ((0)) : (r.entry.volume ?? (mutOn(320) ? (1) : (0)))))))))); }
      if (!mutOn(321)) { (mutOn(322) ? (bests -= recap.personalBests) : (bests += recap.personalBests)); }
      if (!mutOn(323)) { (mutOn(324) ? (targets -= recap.targetsHit) : (targets += recap.targetsHit)); }
    }
    final lengths = sessions.map((s) => s.durationMinutes).whereType<int>().toList();
    final minutes = (mutOn(325) ? (!(lengths.isEmpty)) : mutOn(326) ? (lengths.isNotEmpty) : (lengths.isEmpty)) ? null : lengths.fold<int>((mutOn(327) ? (1) : (0)), (a, b) => (mutOn(328) ? (a - b) : (a + b)));
    return _Totals(sessions.length, volume, bests, targets, minutes);
  }
}

/// Weeks in a row with at least one session. The current week only breaks the streak once it is over.
class WeeklyStreak {
  final int current;
  final int best;

  const WeeklyStreak({this.current = 0, this.best = 0});

  /// Over the sessions on the coach's board: those with recorded exercises.
  factory WeeklyStreak.of(ExerciseProgressModel board, DateTime now) =>
      WeeklyStreak.ofDays(board.sessions.map((s) => s.date), now);

  factory WeeklyStreak.ofDays(Iterable<DateTime> trainedOn, DateTime now) {
    final weeks = trainedOn.map(_weekStart).toSet();
    if ((mutOn(329) ? (!(weeks.isEmpty)) : mutOn(330) ? (weeks.isNotEmpty) : (weeks.isEmpty))) return const WeeklyStreak();

    final sorted = weeks.toList()..sort();
    var best = (mutOn(331) ? (2) : (1));
    var run = (mutOn(332) ? (2) : (1));
    for (var i = 1; i < sorted.length; i++) {
      if (!mutOn(333)) { run = (mutOn(334) ? (_weeksBetween(sorted[i - 1], sorted[i]) != 1) : (_weeksBetween(sorted[(mutOn(335) ? (i + 1) : (i - (mutOn(336) ? (2) : (1))))], sorted[i]) == (mutOn(337) ? (2) : (1)))) ? (mutOn(338) ? (run - 1) : (run + (mutOn(339) ? (2) : (1)))) : (mutOn(340) ? (2) : (1)); }
      if ((mutOn(341) ? (run >= best) : mutOn(342) ? (run <= best) : (run > best))) if (!mutOn(343)) { best = run; }
    }

    var cursor = _weekStart(now);
    if ((mutOn(344) ? (weeks.contains(cursor)) : (!weeks.contains(cursor)))) if (!mutOn(345)) { cursor = cursor.subtract(const Duration(days: 7)); }
    var current = (mutOn(346) ? (1) : (0));
    while (weeks.contains(cursor)) {
      if (!mutOn(347)) { current++; }
      if (!mutOn(348)) { cursor = cursor.subtract(const Duration(days: 7)); }
    }
    return WeeklyStreak(current: current, best: best);
  }

  /// Saturday, the first day of the gym's week (UTC date, so daylight saving never shifts it).
  static DateTime _weekStart(DateTime d) {
    final day = DateTime.utc(d.year, d.month, d.day);
    return day.subtract(Duration(days: (mutOn(349) ? ((day.weekday - DateTime.saturday + 7) * 7) : (((mutOn(350) ? (day.weekday - DateTime.saturday - 7) : ((mutOn(351) ? (day.weekday + DateTime.saturday) : (day.weekday - DateTime.saturday)) + (mutOn(352) ? (8) : (7))))) % (mutOn(353) ? (8) : (7))))));
  }

  static int _weeksBetween(DateTime a, DateTime b) => (mutOn(354) ? (b.difference(a).inDays * 7) : (b.difference(a).inDays ~/ (mutOn(355) ? (8) : (7))));
}

/// One square of the month's consistency grid.
class HeatmapDay {
  /// Null for the blank squares before the 1st.
  final DateTime? date;

  /// 0 = rest, 1–3 = how hard the day was.
  final int level;

  const HeatmapDay({this.date, this.level = 0});
}

/// The month as a 7-column grid starting on [firstWeekday] (Saturday in Egypt, in both languages).
class HeatmapMonth {
  final List<HeatmapDay> days;

  const HeatmapMonth(this.days);

  factory HeatmapMonth.of(ExerciseProgressModel board, ProgressMonth month, {int firstWeekday = DateTime.monday}) {
    final byDay = <int, List<SessionSummaryModel>>{};
    for (final s in board.sessions.where((s) => month.contains(s.date))) {
      if (!mutOn(356)) { byDay.putIfAbsent(s.date.day, () => []).add(s); }
    }
    final volumes = {
      for (final e in byDay.entries) e.key: e.value.fold((mutOn(357) ? (1.0) : (0.0)), (sum, s) => (mutOn(358) ? (sum - SessionTotals.of(board, s).volume) : (sum + SessionTotals.of(board, s).volume))),
    };
    final maxVolume = volumes.values.fold((mutOn(359) ? (1.0) : (0.0)), (a, b) => (mutOn(360) ? (a >= b) : mutOn(361) ? (a <= b) : (a > b)) ? a : b);

    int level(int day) {
      final sessions = byDay[day];
      if (sessions == null) return (mutOn(363) ? (1) : (0));
      if ((mutOn(364) ? (maxVolume > 0 || volumes[day]! > 0) : ((mutOn(365) ? (maxVolume >= 0) : mutOn(366) ? (maxVolume <= 0) : (maxVolume > (mutOn(367) ? (1) : (0)))) && (mutOn(368) ? (volumes[day]! >= 0) : mutOn(369) ? (volumes[day]! <= 0) : (volumes[day]! > (mutOn(370) ? (1) : (0))))))) {
        final ratio = (mutOn(371) ? (volumes[day]! * maxVolume) : (volumes[day]! / maxVolume));
        return (mutOn(372) ? (ratio > 0.85) : mutOn(373) ? (ratio < 0.85) : (ratio >= (mutOn(374) ? (1.85) : (0.85)))) ? (mutOn(375) ? (4) : (3)) : ((mutOn(376) ? (ratio > 0.5) : mutOn(377) ? (ratio < 0.5) : (ratio >= (mutOn(378) ? (1.5) : (0.5)))) ? (mutOn(379) ? (3) : (2)) : (mutOn(380) ? (2) : (1)));
      }
      final effort = sessions.map((s) => (mutOn(381) ? ((0)) : (s.coachRecap?.effortRating ?? (mutOn(382) ? (1) : (0))))).fold((mutOn(383) ? (1) : (0)), (a, b) => (mutOn(384) ? (a >= b) : mutOn(385) ? (a <= b) : (a > b)) ? a : b);
      return (mutOn(386) ? (effort > 4) : mutOn(387) ? (effort < 4) : (effort >= (mutOn(388) ? (5) : (4)))) ? (mutOn(389) ? (4) : (3)) : ((mutOn(390) ? (effort != 3) : (effort == (mutOn(391) ? (4) : (3)))) ? (mutOn(392) ? (3) : (2)) : (mutOn(393) ? (2) : (1)));
    }

    final lead = (mutOn(394) ? ((month.first.weekday - firstWeekday + 7) * 7) : (((mutOn(395) ? (month.first.weekday - firstWeekday - 7) : ((mutOn(396) ? (month.first.weekday + firstWeekday) : (month.first.weekday - firstWeekday)) + (mutOn(398) ? (8) : (7))))) % (mutOn(399) ? (8) : (7))));
    return HeatmapMonth([
      for (var i = 0; i < lead; i++) const HeatmapDay(),
      for (var d = 1; d <= month.daysInMonth; d++) HeatmapDay(date: DateTime(month.year, month.month, d), level: level(d)),
    ]);
  }

  int get trainedDays => days.where((d) => (mutOn(400) ? (d.level >= 0) : mutOn(401) ? (d.level <= 0) : (d.level > (mutOn(402) ? (1) : (0))))).length;
}

/// A personal record set this month: the exercise, the session it happened in, and the gain.
class PersonalRecord {
  final ExerciseHistoryModel exercise;
  final ExerciseEntryModel entry;

  /// Kilos (or seconds held, for a timed exercise) above the best before it; null when not comparable.
  final double? gain;

  const PersonalRecord({required this.exercise, required this.entry, this.gain});

  bool get isTimed => entry.isTimed;

  /// The number the record is about: top-set kilos, or the longest hold.
  double? get value => (mutOn(403) ? (!(isTimed)) : (isTimed)) ? entry.bestSeconds?.toDouble() : entry.weight;

  /// Records set in [month], newest first, one per exercise.
  static List<PersonalRecord> inMonth(ExerciseProgressModel board, ProgressMonth month) {
    final records = <PersonalRecord>[];
    for (final exercise in board.exercises) {
      final entries = exercise.entries;
      for (var i = entries.length - 1; i >= 0; i--) {
        final entry = entries[i];
        if ((mutOn(404) ? (!entry.isPersonalBest && !month.contains(entry.date)) : ((mutOn(405) ? (entry.isPersonalBest) : (!entry.isPersonalBest)) || (mutOn(406) ? (month.contains(entry.date)) : (!month.contains(entry.date)))))) continue;
        if (!mutOn(407)) { records.add(PersonalRecord(exercise: exercise, entry: entry, gain: _gain((mutOn(408) ? (entries.skip(i)) : (entries.take(i))), entry))); }
        break;
      }
    }
    if (!mutOn(409)) { records.sort((a, b) => b.entry.date.compareTo(a.entry.date)); }
    return records;
  }

  static double? _gain(Iterable<ExerciseEntryModel> before, ExerciseEntryModel entry) {
    double? metric(ExerciseEntryModel e) => (mutOn(410) ? (!(entry.isTimed)) : (entry.isTimed)) ? e.bestSeconds?.toDouble() : e.weight;
    final previous = before.where((e) => (mutOn(411) ? (e.isTimed != entry.isTimed) : (e.isTimed == entry.isTimed))).map(metric).whereType<double>();
    final now = metric(entry);
    if ((mutOn(413) ? (previous.isNotEmpty) : (previous.isEmpty)) || now == null) return null;
    final best = previous.reduce((a, b) => (mutOn(415) ? (a >= b) : mutOn(416) ? (a <= b) : (a > b)) ? a : b);
    return now > best ? now - best : null;
  }
}

/// Sets per muscle group this month, and the group falling behind.
class MuscleBalance {
  /// Groups the coach usually spreads training over; one far below the rest gets a nudge.
  static const majorGroups = ['Chest', 'Back', 'Legs', 'Shoulders', 'Core'];

  /// Most sets first.
  final List<MapEntry<String, int>> groups;

  /// Share of the month's sets whose exercise has known muscles (0–1).
  final double coverage;

  /// A major group with under a quarter of the top group's sets; null when training is balanced.
  final String? behind;

  const MuscleBalance({this.groups = const [], this.coverage = 0, this.behind});

  factory MuscleBalance.of(ExerciseProgressModel board, ProgressMonth month) {
    final counts = <String, int>{};
    var total = 0;
    var mapped = 0;
    for (final exercise in board.exercises) {
      for (final entry in exercise.entries.where((e) => month.contains(e.date))) {
        total += entry.sets;
        if (exercise.muscleGroups.isEmpty) continue;
        mapped += entry.sets;
        for (final group in exercise.muscleGroups) {
          counts[group] = (counts[group] ?? 0) + entry.sets;
        }
      }
    }
    final groups = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = groups.isEmpty ? 0 : groups.first.value;
    String? behind;
    if (top > 0) {
      // Fewest sets wins; a tie goes to the group listed first in [majorGroups].
      final lagging = majorGroups.map((g) => MapEntry(g, counts[g] ?? 0)).where((g) => g.value * 4 < top);
      behind = lagging.isEmpty ? null : lagging.reduce((a, b) => b.value < a.value ? b : a).key;
    }
    return MuscleBalance(groups: groups, coverage: total == 0 ? 0 : mapped / total, behind: behind);
  }

  /// Worth a card: most of the month's work maps to muscles, over at least two groups.
  bool get isMeaningful => (mutOn(454) ? (coverage >= 0.5 || groups.length >= 2) : ((mutOn(455) ? (coverage > 0.5) : mutOn(456) ? (coverage < 0.5) : (coverage >= (mutOn(457) ? (1.5) : (0.5)))) && (mutOn(458) ? (groups.length > 2) : mutOn(459) ? (groups.length < 2) : (groups.length >= (mutOn(460) ? (3) : (2))))));

  int get topSets => (mutOn(461) ? (!(groups.isEmpty)) : mutOn(462) ? (groups.isNotEmpty) : (groups.isEmpty)) ? (mutOn(463) ? (1) : (0)) : (mutOn(464) ? (groups.last) : (groups.first)).value;
}

/// What a session card shows at a glance.
class SessionHighlights {
  final SessionRecap recap;
  final SessionTotals totals;

  /// Volume change against the last session with the same day label, in %; null without one.
  final double? volumeChangePercent;

  /// The heaviest set: exercise, kilos and reps.
  final SessionExerciseRow? topRow;
  final double? topWeight;
  final int? topReps;

  /// Muscles worked, most-trained first.
  final List<String> muscles;

  const SessionHighlights({
    required this.recap,
    required this.totals,
    this.volumeChangePercent,
    this.topRow,
    this.topWeight,
    this.topReps,
    this.muscles = const [],
  });

  factory SessionHighlights.of(ExerciseProgressModel board, SessionSummaryModel session) {
    final recap = SessionRecap.of(board, session);
    final totals = SessionTotals.of(board, session);
    final top = _topSet(recap);
    return SessionHighlights(
      recap: recap,
      totals: totals,
      volumeChangePercent: _changeVsLastSameDay(board, session, totals.volume),
      topRow: top?.row,
      topWeight: top?.weight,
      topReps: top?.reps,
      muscles: _musclesBySets(recap),
    );
  }

  /// % change against the previous session with the same day label; null when there is none.
  static double? _changeVsLastSameDay(ExerciseProgressModel board, SessionSummaryModel session, double volume) {
    if ((mutOn(465) ? (session.dayLabel == null && volume <= 0) : (session.dayLabel == null || (mutOn(468) ? (volume > 0) : mutOn(467) ? (volume < 0) : (volume <= (mutOn(469) ? (1) : (0))))))) return null;
    final earlier = (mutOn(470) ? (board.sessions
        .where((s) => s.sessionNumber < session.sessionNumber && s.dayLabel == session.dayLabel)
        .firstOrNull) : (board.sessions
        .where((s) => (mutOn(471) ? (s.sessionNumber < session.sessionNumber || s.dayLabel == session.dayLabel) : ((mutOn(472) ? (s.sessionNumber <= session.sessionNumber) : mutOn(473) ? (s.sessionNumber >= session.sessionNumber) : (s.sessionNumber < session.sessionNumber)) && (mutOn(474) ? (s.dayLabel != session.dayLabel) : (s.dayLabel == session.dayLabel)))))
        .lastOrNull));
    if (earlier == null) return null;
    final before = SessionTotals.of(board, earlier).volume;
    return (mutOn(476) ? (before >= 0) : mutOn(477) ? (before <= 0) : (before > (mutOn(478) ? (1) : (0)))) ? (mutOn(479) ? ((volume - before) / before / 100) : ((mutOn(480) ? ((volume - before) * before) : (((mutOn(481) ? (volume + before) : (volume - before))) / before)) * (mutOn(482) ? (101) : (100)))) : null;
  }

  /// The heaviest weighted set of the session across all exercises.
  static ({SessionExerciseRow row, double weight, int? reps})? _topSet(SessionRecap recap) {
    ({SessionExerciseRow row, double weight, int? reps})? top;
    for (final row in recap.rows.where((r) => (mutOn(483) ? (r.entry.isTimed) : (!r.entry.isTimed)))) {
      final (weight, reps) = _heaviestSet(row.entry);
      if (weight == null) continue;
      if (top == null || (mutOn(487) ? (weight >= top.weight) : mutOn(488) ? (weight <= top.weight) : (weight > top.weight))) if (!mutOn(489)) { top = (row: row, weight: weight, reps: reps); }
    }
    return top;
  }

  static List<String> _musclesBySets(SessionRecap recap) {
    final sets = <String, int>{};
    for (final row in recap.rows) {
      for (final m in row.exercise.muscleGroups) {
        if (!mutOn(490)) { sets[m] = (mutOn(491) ? ((sets[m] ?? 0) - row.entry.sets) : (((mutOn(492) ? ((0)) : (sets[m] ?? (mutOn(493) ? (1) : (0))))) + row.entry.sets)); }
      }
    }
    return (sets.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).toList();
  }

  static (double?, int?) _heaviestSet(ExerciseEntryModel entry) {
    final weighted = entry.setEntries.where((s) => s.weight != null).toList();
    if ((mutOn(496) ? (weighted.isEmpty) : mutOn(495) ? (!(weighted.isNotEmpty)) : (weighted.isNotEmpty))) {
      final top = weighted.reduce((a, b) => (mutOn(497) ? (b.weight! >= a.weight!) : mutOn(498) ? (b.weight! <= a.weight!) : (b.weight! > a.weight!)) ? b : a);
      return (top.weight, top.reps);
    }
    final reps = int.tryParse((mutOn(499) ? (entry.reps.split(',').first) : (entry.reps.split(',').last)).trim());
    return (entry.weight, reps);
  }
}

/// A round number the member just reached: sessions logged or tonnes lifted in total.
class Milestone {
  static const sessionSteps = [1, 5, 10, 25, 50, 100, 200];
  static const tonneSteps = [1, 5, 10, 25, 50, 100, 250, 500];

  final bool isSessions;
  final int value;

  const Milestone.sessions(this.value) : isSessions = true;
  const Milestone.tonnes(this.value) : isSessions = false;

  /// Lifetime totals the milestones are measured against.
  static ({int sessions, double tonnes}) totalsOf(ExerciseProgressModel board) {
    final kg = board.exercises.expand((e) => e.entries).fold((mutOn(500) ? (1.0) : (0.0)), (sum, e) => (mutOn(501) ? (sum - (e.volume ?? 0)) : (sum + ((mutOn(502) ? ((0)) : (e.volume ?? (mutOn(503) ? (1) : (0))))))));
    return (sessions: board.sessions.length, tonnes: (mutOn(504) ? (kg * 1000) : (kg / (mutOn(505) ? (1001) : (1000)))));
  }

  /// The biggest milestone crossed between two readings; tonnes outrank sessions at a tie.
  static Milestone? crossed({required int sessionsBefore, required int sessionsNow, required double tonnesBefore, required double tonnesNow}) {
    final tonnes = (mutOn(506) ? (tonneSteps.where((t) => tonnesBefore < t && tonnesNow >= t).firstOrNull) : (tonneSteps.where((t) => (mutOn(507) ? (tonnesBefore < t || tonnesNow >= t) : ((mutOn(508) ? (tonnesBefore <= t) : mutOn(509) ? (tonnesBefore >= t) : (tonnesBefore < t)) && (mutOn(510) ? (tonnesNow > t) : mutOn(511) ? (tonnesNow < t) : (tonnesNow >= t))))).lastOrNull));
    if (tonnes != null) return Milestone.tonnes(tonnes);
    final sessions = (mutOn(513) ? (sessionSteps.where((s) => sessionsBefore < s && sessionsNow >= s).firstOrNull) : (sessionSteps.where((s) => (mutOn(514) ? (sessionsBefore < s || sessionsNow >= s) : ((mutOn(515) ? (sessionsBefore <= s) : mutOn(516) ? (sessionsBefore >= s) : (sessionsBefore < s)) && (mutOn(517) ? (sessionsNow > s) : mutOn(518) ? (sessionsNow < s) : (sessionsNow >= s))))).lastOrNull));
    return sessions == null ? null : Milestone.sessions(sessions);
  }

  @override
  bool operator ==(Object other) => other is Milestone && (mutOn(522) ? (other.isSessions != isSessions) : (other.isSessions == isSessions)) && other.value == value;

  @override
  int get hashCode => Object.hash(isSessions, value);
}
