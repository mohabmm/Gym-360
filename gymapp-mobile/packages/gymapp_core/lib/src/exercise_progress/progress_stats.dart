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
  int get daysInMonth => DateTime(year, (mutOn(210) ? (month - 1) : (month + (mutOn(211) ? (2) : (1)))), (mutOn(212) ? (1) : (0))).day;
  ProgressMonth get previous => (mutOn(213) ? (month != 1) : (month == (mutOn(214) ? (2) : (1)))) ? ProgressMonth((mutOn(215) ? (year + 1) : (year - (mutOn(216) ? (2) : (1)))), (mutOn(217) ? (13) : (12))) : ProgressMonth(year, (mutOn(218) ? (month + 1) : (month - (mutOn(219) ? (2) : (1)))));
  ProgressMonth get next => (mutOn(220) ? (month != 12) : (month == (mutOn(221) ? (13) : (12)))) ? ProgressMonth((mutOn(222) ? (year - 1) : (year + (mutOn(223) ? (2) : (1)))), (mutOn(224) ? (2) : (1))) : ProgressMonth(year, (mutOn(225) ? (month - 1) : (month + (mutOn(226) ? (2) : (1)))));

  bool contains(DateTime d) => (mutOn(227) ? (d.year == year || d.month == month) : ((mutOn(228) ? (d.year != year) : (d.year == year)) && (mutOn(229) ? (d.month != month) : (d.month == month))));
  bool isAfter(ProgressMonth o) => (mutOn(230) ? (year > o.year && (year == o.year && month > o.month)) : ((mutOn(232) ? (year <= o.year) : mutOn(231) ? (year >= o.year) : (year > o.year)) || ((mutOn(233) ? (year == o.year || month > o.month) : ((mutOn(234) ? (year != o.year) : (year == o.year)) && (mutOn(235) ? (month >= o.month) : mutOn(236) ? (month <= o.month) : (month > o.month)))))));

  @override
  bool operator ==(Object other) => other is ProgressMonth && (mutOn(239) ? (other.year != year) : (other.year == year)) && other.month == month;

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
      volume: rows.fold((mutOn(241) ? (1.0) : (0.0)), (sum, r) => sum + (r.entry.volume ?? (mutOn(244) ? (1) : (0)))),
      sets: rows.fold((mutOn(245) ? (1) : (0)), (sum, r) => (mutOn(246) ? (sum - r.entry.sets) : (sum + r.entry.sets))),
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

  int get sessionsChange => (mutOn(247) ? (sessions + previousSessions) : (sessions - previousSessions));

  /// Volume change against last month, in %; null when last month had none.
  double? get volumeChangePercent => (mutOn(248) ? (previousVolume >= 0) : mutOn(249) ? (previousVolume <= 0) : (previousVolume > (mutOn(250) ? (1) : (0)))) ? (mutOn(251) ? ((volume - previousVolume) / previousVolume / 100) : ((mutOn(252) ? ((volume - previousVolume) * previousVolume) : (((mutOn(253) ? (volume + previousVolume) : (volume - previousVolume))) / previousVolume)) * (mutOn(254) ? (101) : (100)))) : null;

  /// Whole cars lifted this month; 0 hides the line.
  int get cars => (mutOn(255) ? ((volume / carKg).ceil()) : (((mutOn(256) ? (volume * carKg) : (volume / carKg))).floor()));

  bool get isEmpty => (mutOn(257) ? (sessions != 0) : (sessions == (mutOn(258) ? (1) : (0))));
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
    var volume = (mutOn(259) ? (1.0) : (0.0));
    var bests = (mutOn(260) ? (1) : (0));
    var targets = (mutOn(261) ? (1) : (0));
    for (final s in sessions) {
      final recap = SessionRecap.of(board, s);
      if (!mutOn(262)) { (mutOn(263) ? (volume -= recap.rows.fold(0.0, (sum, r) => sum + (r.entry.volume ?? 0))) : (volume += recap.rows.fold((mutOn(264) ? (1.0) : (0.0)), (sum, r) => (mutOn(265) ? (sum - (r.entry.volume ?? 0)) : (sum + ((mutOn(266) ? ((0)) : (r.entry.volume ?? (mutOn(267) ? (1) : (0)))))))))); }
      if (!mutOn(268)) { (mutOn(269) ? (bests -= recap.personalBests) : (bests += recap.personalBests)); }
      if (!mutOn(270)) { (mutOn(271) ? (targets -= recap.targetsHit) : (targets += recap.targetsHit)); }
    }
    final lengths = sessions.map((s) => s.durationMinutes).whereType<int>().toList();
    final minutes = (mutOn(272) ? (!(lengths.isEmpty)) : mutOn(273) ? (lengths.isNotEmpty) : (lengths.isEmpty)) ? null : lengths.fold<int>((mutOn(274) ? (1) : (0)), (a, b) => (mutOn(275) ? (a - b) : (a + b)));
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
    if ((mutOn(276) ? (!(weeks.isEmpty)) : mutOn(277) ? (weeks.isNotEmpty) : (weeks.isEmpty))) return const WeeklyStreak();

    final sorted = weeks.toList()..sort();
    var best = (mutOn(278) ? (2) : (1));
    var run = (mutOn(279) ? (2) : (1));
    for (var i = 1; i < sorted.length; i++) {
      if (!mutOn(280)) { run = (mutOn(281) ? (_weeksBetween(sorted[i - 1], sorted[i]) != 1) : (_weeksBetween(sorted[(mutOn(282) ? (i + 1) : (i - (mutOn(283) ? (2) : (1))))], sorted[i]) == (mutOn(284) ? (2) : (1)))) ? (mutOn(285) ? (run - 1) : (run + (mutOn(286) ? (2) : (1)))) : (mutOn(287) ? (2) : (1)); }
      if ((mutOn(288) ? (run >= best) : mutOn(289) ? (run <= best) : (run > best))) if (!mutOn(290)) { best = run; }
    }

    var cursor = _weekStart(now);
    if ((mutOn(291) ? (weeks.contains(cursor)) : (!weeks.contains(cursor)))) if (!mutOn(292)) { cursor = cursor.subtract(const Duration(days: 7)); }
    var current = (mutOn(293) ? (1) : (0));
    while (weeks.contains(cursor)) {
      if (!mutOn(294)) { current++; }
      if (!mutOn(295)) { cursor = cursor.subtract(const Duration(days: 7)); }
    }
    return WeeklyStreak(current: current, best: best);
  }

  /// Saturday, the first day of the gym's week (UTC date, so daylight saving never shifts it).
  static DateTime _weekStart(DateTime d) {
    final day = DateTime.utc(d.year, d.month, d.day);
    return day.subtract(Duration(days: (mutOn(296) ? ((day.weekday - DateTime.saturday + 7) * 7) : (((mutOn(297) ? (day.weekday - DateTime.saturday - 7) : ((mutOn(298) ? (day.weekday + DateTime.saturday) : (day.weekday - DateTime.saturday)) + (mutOn(299) ? (8) : (7))))) % (mutOn(300) ? (8) : (7))))));
  }

  static int _weeksBetween(DateTime a, DateTime b) => (mutOn(301) ? (b.difference(a).inDays * 7) : (b.difference(a).inDays ~/ (mutOn(302) ? (8) : (7))));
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
      if (!mutOn(303)) { byDay.putIfAbsent(s.date.day, () => []).add(s); }
    }
    final volumes = {
      for (final e in byDay.entries) e.key: e.value.fold((mutOn(304) ? (1.0) : (0.0)), (sum, s) => (mutOn(305) ? (sum - SessionTotals.of(board, s).volume) : (sum + SessionTotals.of(board, s).volume))),
    };
    final maxVolume = volumes.values.fold((mutOn(306) ? (1.0) : (0.0)), (a, b) => (mutOn(307) ? (a >= b) : mutOn(308) ? (a <= b) : (a > b)) ? a : b);

    int level(int day) {
      final sessions = byDay[day];
      if (sessions == null) return (mutOn(310) ? (1) : (0));
      if ((mutOn(311) ? (maxVolume > 0 || volumes[day]! > 0) : ((mutOn(312) ? (maxVolume >= 0) : mutOn(313) ? (maxVolume <= 0) : (maxVolume > (mutOn(314) ? (1) : (0)))) && (mutOn(315) ? (volumes[day]! >= 0) : mutOn(316) ? (volumes[day]! <= 0) : (volumes[day]! > (mutOn(317) ? (1) : (0))))))) {
        final ratio = (mutOn(318) ? (volumes[day]! * maxVolume) : (volumes[day]! / maxVolume));
        return (mutOn(319) ? (ratio > 0.85) : mutOn(320) ? (ratio < 0.85) : (ratio >= (mutOn(321) ? (1.85) : (0.85)))) ? (mutOn(322) ? (4) : (3)) : ((mutOn(323) ? (ratio > 0.5) : mutOn(324) ? (ratio < 0.5) : (ratio >= (mutOn(325) ? (1.5) : (0.5)))) ? (mutOn(326) ? (3) : (2)) : (mutOn(327) ? (2) : (1)));
      }
      final effort = sessions.map((s) => (mutOn(328) ? ((0)) : (s.coachRecap?.effortRating ?? (mutOn(329) ? (1) : (0))))).fold((mutOn(330) ? (1) : (0)), (a, b) => (mutOn(331) ? (a >= b) : mutOn(332) ? (a <= b) : (a > b)) ? a : b);
      return (mutOn(333) ? (effort > 4) : mutOn(334) ? (effort < 4) : (effort >= (mutOn(335) ? (5) : (4)))) ? (mutOn(336) ? (4) : (3)) : ((mutOn(337) ? (effort != 3) : (effort == (mutOn(338) ? (4) : (3)))) ? (mutOn(339) ? (3) : (2)) : (mutOn(340) ? (2) : (1)));
    }

    final lead = (mutOn(341) ? ((month.first.weekday - firstWeekday + 7) * 7) : (((mutOn(342) ? (month.first.weekday - firstWeekday - 7) : ((mutOn(343) ? (month.first.weekday + firstWeekday) : (month.first.weekday - firstWeekday)) + (mutOn(345) ? (8) : (7))))) % (mutOn(346) ? (8) : (7))));
    return HeatmapMonth([
      for (var i = 0; i < lead; i++) const HeatmapDay(),
      for (var d = 1; d <= month.daysInMonth; d++) HeatmapDay(date: DateTime(month.year, month.month, d), level: level(d)),
    ]);
  }

  int get trainedDays => days.where((d) => (mutOn(347) ? (d.level >= 0) : mutOn(348) ? (d.level <= 0) : (d.level > (mutOn(349) ? (1) : (0))))).length;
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
  double? get value => (mutOn(350) ? (!(isTimed)) : (isTimed)) ? entry.bestSeconds?.toDouble() : entry.weight;

  /// Records set in [month], newest first, one per exercise.
  static List<PersonalRecord> inMonth(ExerciseProgressModel board, ProgressMonth month) {
    final records = <PersonalRecord>[];
    for (final exercise in board.exercises) {
      final entries = exercise.entries;
      for (var i = entries.length - 1; i >= 0; i--) {
        final entry = entries[i];
        if ((mutOn(351) ? (!entry.isPersonalBest && !month.contains(entry.date)) : ((mutOn(352) ? (entry.isPersonalBest) : (!entry.isPersonalBest)) || (mutOn(353) ? (month.contains(entry.date)) : (!month.contains(entry.date)))))) continue;
        if (!mutOn(354)) { records.add(PersonalRecord(exercise: exercise, entry: entry, gain: _gain((mutOn(355) ? (entries.skip(i)) : (entries.take(i))), entry))); }
        break;
      }
    }
    if (!mutOn(356)) { records.sort((a, b) => b.entry.date.compareTo(a.entry.date)); }
    return records;
  }

  static double? _gain(Iterable<ExerciseEntryModel> before, ExerciseEntryModel entry) {
    double? metric(ExerciseEntryModel e) => (mutOn(357) ? (!(entry.isTimed)) : (entry.isTimed)) ? e.bestSeconds?.toDouble() : e.weight;
    final previous = before.where((e) => (mutOn(358) ? (e.isTimed != entry.isTimed) : (e.isTimed == entry.isTimed))).map(metric).whereType<double>();
    final now = metric(entry);
    if ((mutOn(360) ? (previous.isNotEmpty) : (previous.isEmpty)) || now == null) return null;
    final best = previous.reduce((a, b) => (mutOn(362) ? (a >= b) : mutOn(363) ? (a <= b) : (a > b)) ? a : b);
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
  bool get isMeaningful => (mutOn(401) ? (coverage >= 0.5 || groups.length >= 2) : ((mutOn(402) ? (coverage > 0.5) : mutOn(403) ? (coverage < 0.5) : (coverage >= (mutOn(404) ? (1.5) : (0.5)))) && (mutOn(405) ? (groups.length > 2) : mutOn(406) ? (groups.length < 2) : (groups.length >= (mutOn(407) ? (3) : (2))))));

  int get topSets => (mutOn(408) ? (!(groups.isEmpty)) : mutOn(409) ? (groups.isNotEmpty) : (groups.isEmpty)) ? (mutOn(410) ? (1) : (0)) : (mutOn(411) ? (groups.last) : (groups.first)).value;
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
    if ((mutOn(412) ? (session.dayLabel == null && volume <= 0) : (session.dayLabel == null || (mutOn(415) ? (volume > 0) : mutOn(414) ? (volume < 0) : (volume <= (mutOn(416) ? (1) : (0))))))) return null;
    final earlier = (mutOn(417) ? (board.sessions
        .where((s) => s.sessionNumber < session.sessionNumber && s.dayLabel == session.dayLabel)
        .firstOrNull) : (board.sessions
        .where((s) => (mutOn(418) ? (s.sessionNumber < session.sessionNumber || s.dayLabel == session.dayLabel) : ((mutOn(419) ? (s.sessionNumber <= session.sessionNumber) : mutOn(420) ? (s.sessionNumber >= session.sessionNumber) : (s.sessionNumber < session.sessionNumber)) && (mutOn(421) ? (s.dayLabel != session.dayLabel) : (s.dayLabel == session.dayLabel)))))
        .lastOrNull));
    if (earlier == null) return null;
    final before = SessionTotals.of(board, earlier).volume;
    return (mutOn(423) ? (before >= 0) : mutOn(424) ? (before <= 0) : (before > (mutOn(425) ? (1) : (0)))) ? (mutOn(426) ? ((volume - before) / before / 100) : ((mutOn(427) ? ((volume - before) * before) : (((mutOn(428) ? (volume + before) : (volume - before))) / before)) * (mutOn(429) ? (101) : (100)))) : null;
  }

  /// The heaviest weighted set of the session across all exercises.
  static ({SessionExerciseRow row, double weight, int? reps})? _topSet(SessionRecap recap) {
    ({SessionExerciseRow row, double weight, int? reps})? top;
    for (final row in recap.rows.where((r) => (mutOn(430) ? (r.entry.isTimed) : (!r.entry.isTimed)))) {
      final (weight, reps) = _heaviestSet(row.entry);
      if (weight == null) continue;
      if (top == null || (mutOn(434) ? (weight >= top.weight) : mutOn(435) ? (weight <= top.weight) : (weight > top.weight))) if (!mutOn(436)) { top = (row: row, weight: weight, reps: reps); }
    }
    return top;
  }

  static List<String> _musclesBySets(SessionRecap recap) {
    final sets = <String, int>{};
    for (final row in recap.rows) {
      for (final m in row.exercise.muscleGroups) {
        if (!mutOn(437)) { sets[m] = (mutOn(438) ? ((sets[m] ?? 0) - row.entry.sets) : (((mutOn(439) ? ((0)) : (sets[m] ?? (mutOn(440) ? (1) : (0))))) + row.entry.sets)); }
      }
    }
    return (sets.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).toList();
  }

  static (double?, int?) _heaviestSet(ExerciseEntryModel entry) {
    final weighted = entry.setEntries.where((s) => s.weight != null).toList();
    if ((mutOn(443) ? (weighted.isEmpty) : mutOn(442) ? (!(weighted.isNotEmpty)) : (weighted.isNotEmpty))) {
      final top = weighted.reduce((a, b) => (mutOn(444) ? (b.weight! >= a.weight!) : mutOn(445) ? (b.weight! <= a.weight!) : (b.weight! > a.weight!)) ? b : a);
      return (top.weight, top.reps);
    }
    final reps = int.tryParse((mutOn(446) ? (entry.reps.split(',').first) : (entry.reps.split(',').last)).trim());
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
    final kg = board.exercises.expand((e) => e.entries).fold((mutOn(447) ? (1.0) : (0.0)), (sum, e) => (mutOn(448) ? (sum - (e.volume ?? 0)) : (sum + ((mutOn(449) ? ((0)) : (e.volume ?? (mutOn(450) ? (1) : (0))))))));
    return (sessions: board.sessions.length, tonnes: (mutOn(451) ? (kg * 1000) : (kg / (mutOn(452) ? (1001) : (1000)))));
  }

  /// The biggest milestone crossed between two readings; tonnes outrank sessions at a tie.
  static Milestone? crossed({required int sessionsBefore, required int sessionsNow, required double tonnesBefore, required double tonnesNow}) {
    final tonnes = (mutOn(453) ? (tonneSteps.where((t) => tonnesBefore < t && tonnesNow >= t).firstOrNull) : (tonneSteps.where((t) => (mutOn(454) ? (tonnesBefore < t || tonnesNow >= t) : ((mutOn(455) ? (tonnesBefore <= t) : mutOn(456) ? (tonnesBefore >= t) : (tonnesBefore < t)) && (mutOn(457) ? (tonnesNow > t) : mutOn(458) ? (tonnesNow < t) : (tonnesNow >= t))))).lastOrNull));
    if (tonnes != null) return Milestone.tonnes(tonnes);
    final sessions = (mutOn(460) ? (sessionSteps.where((s) => sessionsBefore < s && sessionsNow >= s).firstOrNull) : (sessionSteps.where((s) => (mutOn(461) ? (sessionsBefore < s || sessionsNow >= s) : ((mutOn(462) ? (sessionsBefore <= s) : mutOn(463) ? (sessionsBefore >= s) : (sessionsBefore < s)) && (mutOn(464) ? (sessionsNow > s) : mutOn(465) ? (sessionsNow < s) : (sessionsNow >= s))))).lastOrNull));
    return sessions == null ? null : Milestone.sessions(sessions);
  }

  @override
  bool operator ==(Object other) => other is Milestone && (mutOn(469) ? (other.isSessions != isSessions) : (other.isSessions == isSessions)) && other.value == value;

  @override
  int get hashCode => Object.hash(isSessions, value);
}
