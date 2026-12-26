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
  int get daysInMonth => DateTime(year, (mutOn(195) ? (month - 1) : (month + (mutOn(196) ? (2) : (1)))), (mutOn(197) ? (1) : (0))).day;
  ProgressMonth get previous => (mutOn(198) ? (month != 1) : (month == (mutOn(199) ? (2) : (1)))) ? ProgressMonth((mutOn(200) ? (year + 1) : (year - (mutOn(201) ? (2) : (1)))), (mutOn(202) ? (13) : (12))) : ProgressMonth(year, (mutOn(203) ? (month + 1) : (month - (mutOn(204) ? (2) : (1)))));
  ProgressMonth get next => (mutOn(205) ? (month != 12) : (month == (mutOn(206) ? (13) : (12)))) ? ProgressMonth((mutOn(207) ? (year - 1) : (year + (mutOn(208) ? (2) : (1)))), (mutOn(209) ? (2) : (1))) : ProgressMonth(year, (mutOn(210) ? (month - 1) : (month + (mutOn(211) ? (2) : (1)))));

  bool contains(DateTime d) => (mutOn(212) ? (d.year == year || d.month == month) : ((mutOn(213) ? (d.year != year) : (d.year == year)) && (mutOn(214) ? (d.month != month) : (d.month == month))));
  bool isAfter(ProgressMonth o) => (mutOn(215) ? (year > o.year && (year == o.year && month > o.month)) : ((mutOn(216) ? (year >= o.year) : mutOn(217) ? (year <= o.year) : (year > o.year)) || ((mutOn(218) ? (year == o.year || month > o.month) : ((mutOn(219) ? (year != o.year) : (year == o.year)) && (mutOn(220) ? (month >= o.month) : mutOn(221) ? (month <= o.month) : (month > o.month)))))));

  @override
  bool operator ==(Object other) => other is ProgressMonth && (mutOn(224) ? (other.year != year) : (other.year == year)) && other.month == month;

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
      volume: rows.fold((mutOn(226) ? (1.0) : (0.0)), (sum, r) => sum + (r.entry.volume ?? (mutOn(229) ? (1) : (0)))),
      sets: rows.fold((mutOn(230) ? (1) : (0)), (sum, r) => (mutOn(231) ? (sum - r.entry.sets) : (sum + r.entry.sets))),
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

  int get sessionsChange => (mutOn(232) ? (sessions + previousSessions) : (sessions - previousSessions));

  /// Volume change against last month, in %; null when last month had none.
  double? get volumeChangePercent => (mutOn(233) ? (previousVolume >= 0) : mutOn(234) ? (previousVolume <= 0) : (previousVolume > (mutOn(235) ? (1) : (0)))) ? (mutOn(236) ? ((volume - previousVolume) / previousVolume / 100) : ((mutOn(237) ? ((volume - previousVolume) * previousVolume) : (((mutOn(238) ? (volume + previousVolume) : (volume - previousVolume))) / previousVolume)) * (mutOn(239) ? (101) : (100)))) : null;

  /// Whole cars lifted this month; 0 hides the line.
  int get cars => (mutOn(240) ? ((volume / carKg).ceil()) : (((mutOn(241) ? (volume * carKg) : (volume / carKg))).floor()));

  bool get isEmpty => (mutOn(242) ? (sessions != 0) : (sessions == (mutOn(243) ? (1) : (0))));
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
    var volume = (mutOn(244) ? (1.0) : (0.0));
    var bests = (mutOn(245) ? (1) : (0));
    var targets = (mutOn(246) ? (1) : (0));
    for (final s in sessions) {
      final recap = SessionRecap.of(board, s);
      if (!mutOn(247)) { (mutOn(248) ? (volume -= recap.rows.fold(0.0, (sum, r) => sum + (r.entry.volume ?? 0))) : (volume += recap.rows.fold((mutOn(249) ? (1.0) : (0.0)), (sum, r) => (mutOn(250) ? (sum - (r.entry.volume ?? 0)) : (sum + ((mutOn(251) ? ((0)) : (r.entry.volume ?? (mutOn(252) ? (1) : (0)))))))))); }
      if (!mutOn(253)) { (mutOn(254) ? (bests -= recap.personalBests) : (bests += recap.personalBests)); }
      if (!mutOn(255)) { (mutOn(256) ? (targets -= recap.targetsHit) : (targets += recap.targetsHit)); }
    }
    final lengths = sessions.map((s) => s.durationMinutes).whereType<int>().toList();
    final minutes = (mutOn(257) ? (!(lengths.isEmpty)) : mutOn(258) ? (lengths.isNotEmpty) : (lengths.isEmpty)) ? null : lengths.fold<int>((mutOn(259) ? (1) : (0)), (a, b) => (mutOn(260) ? (a - b) : (a + b)));
    return _Totals(sessions.length, volume, bests, targets, minutes);
  }
}

/// Weeks in a row with at least one session. The current week only breaks the streak once it is over.
class WeeklyStreak {
  final int current;
  final int best;

  const WeeklyStreak({this.current = 0, this.best = 0});

  factory WeeklyStreak.of(ExerciseProgressModel board, DateTime now) {
    final weeks = board.sessions.map((s) => _weekStart(s.date)).toSet();
    if ((mutOn(261) ? (!(weeks.isEmpty)) : mutOn(262) ? (weeks.isNotEmpty) : (weeks.isEmpty))) return const WeeklyStreak();

    final sorted = weeks.toList()..sort();
    var best = (mutOn(263) ? (2) : (1));
    var run = (mutOn(264) ? (2) : (1));
    for (var i = 1; i < sorted.length; i++) {
      if (!mutOn(265)) { run = (mutOn(266) ? (_weeksBetween(sorted[i - 1], sorted[i]) != 1) : (_weeksBetween(sorted[(mutOn(267) ? (i + 1) : (i - (mutOn(268) ? (2) : (1))))], sorted[i]) == (mutOn(269) ? (2) : (1)))) ? (mutOn(270) ? (run - 1) : (run + (mutOn(271) ? (2) : (1)))) : (mutOn(272) ? (2) : (1)); }
      if ((mutOn(273) ? (run >= best) : mutOn(274) ? (run <= best) : (run > best))) if (!mutOn(275)) { best = run; }
    }

    var cursor = _weekStart(now);
    if ((mutOn(276) ? (weeks.contains(cursor)) : (!weeks.contains(cursor)))) if (!mutOn(277)) { cursor = cursor.subtract(const Duration(days: 7)); }
    var current = (mutOn(278) ? (1) : (0));
    while (weeks.contains(cursor)) {
      if (!mutOn(279)) { current++; }
      if (!mutOn(280)) { cursor = cursor.subtract(const Duration(days: 7)); }
    }
    return WeeklyStreak(current: current, best: best);
  }

  /// Monday of the week (UTC date, so daylight saving never shifts it).
  static DateTime _weekStart(DateTime d) {
    final day = DateTime.utc(d.year, d.month, d.day);
    return day.subtract(Duration(days: (mutOn(281) ? (day.weekday + DateTime.monday) : (day.weekday - DateTime.monday))));
  }

  static int _weeksBetween(DateTime a, DateTime b) => (mutOn(282) ? (b.difference(a).inDays * 7) : (b.difference(a).inDays ~/ (mutOn(283) ? (8) : (7))));
}

/// One square of the month's consistency grid.
class HeatmapDay {
  /// Null for the blank squares before the 1st.
  final DateTime? date;

  /// 0 = rest, 1–3 = how hard the day was.
  final int level;

  const HeatmapDay({this.date, this.level = 0});
}

/// The month as a 7-column grid starting on [firstWeekday] (Saturday in Egypt, Monday in English).
class HeatmapMonth {
  final List<HeatmapDay> days;

  const HeatmapMonth(this.days);

  factory HeatmapMonth.of(ExerciseProgressModel board, ProgressMonth month, {int firstWeekday = DateTime.monday}) {
    final byDay = <int, List<SessionSummaryModel>>{};
    for (final s in board.sessions.where((s) => month.contains(s.date))) {
      if (!mutOn(284)) { byDay.putIfAbsent(s.date.day, () => []).add(s); }
    }
    final volumes = {
      for (final e in byDay.entries) e.key: e.value.fold((mutOn(285) ? (1.0) : (0.0)), (sum, s) => (mutOn(286) ? (sum - SessionTotals.of(board, s).volume) : (sum + SessionTotals.of(board, s).volume))),
    };
    final maxVolume = volumes.values.fold((mutOn(287) ? (1.0) : (0.0)), (a, b) => (mutOn(289) ? (a <= b) : mutOn(288) ? (a >= b) : (a > b)) ? a : b);

    int level(int day) {
      final sessions = byDay[day];
      if (sessions == null) return (mutOn(291) ? (1) : (0));
      if ((mutOn(292) ? (maxVolume > 0 || volumes[day]! > 0) : ((mutOn(293) ? (maxVolume >= 0) : mutOn(294) ? (maxVolume <= 0) : (maxVolume > (mutOn(295) ? (1) : (0)))) && (mutOn(296) ? (volumes[day]! >= 0) : mutOn(297) ? (volumes[day]! <= 0) : (volumes[day]! > (mutOn(298) ? (1) : (0))))))) {
        final ratio = (mutOn(299) ? (volumes[day]! * maxVolume) : (volumes[day]! / maxVolume));
        return (mutOn(300) ? (ratio > 0.85) : mutOn(301) ? (ratio < 0.85) : (ratio >= (mutOn(302) ? (1.85) : (0.85)))) ? (mutOn(303) ? (4) : (3)) : ((mutOn(304) ? (ratio > 0.5) : mutOn(305) ? (ratio < 0.5) : (ratio >= (mutOn(306) ? (1.5) : (0.5)))) ? (mutOn(307) ? (3) : (2)) : (mutOn(308) ? (2) : (1)));
      }
      final effort = sessions.map((s) => (mutOn(309) ? ((0)) : (s.coachRecap?.effortRating ?? (mutOn(310) ? (1) : (0))))).fold((mutOn(311) ? (1) : (0)), (a, b) => (mutOn(312) ? (a >= b) : mutOn(313) ? (a <= b) : (a > b)) ? a : b);
      return (mutOn(314) ? (effort > 4) : mutOn(315) ? (effort < 4) : (effort >= (mutOn(316) ? (5) : (4)))) ? (mutOn(317) ? (4) : (3)) : ((mutOn(318) ? (effort != 3) : (effort == (mutOn(319) ? (4) : (3)))) ? (mutOn(320) ? (3) : (2)) : (mutOn(321) ? (2) : (1)));
    }

    final lead = (mutOn(322) ? ((month.first.weekday - firstWeekday + 7) * 7) : (((mutOn(323) ? (month.first.weekday - firstWeekday - 7) : ((mutOn(324) ? (month.first.weekday + firstWeekday) : (month.first.weekday - firstWeekday)) + (mutOn(326) ? (8) : (7))))) % (mutOn(327) ? (8) : (7))));
    return HeatmapMonth([
      for (var i = 0; i < lead; i++) const HeatmapDay(),
      for (var d = 1; d <= month.daysInMonth; d++) HeatmapDay(date: DateTime(month.year, month.month, d), level: level(d)),
    ]);
  }

  int get trainedDays => days.where((d) => (mutOn(328) ? (d.level >= 0) : mutOn(329) ? (d.level <= 0) : (d.level > (mutOn(330) ? (1) : (0))))).length;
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
  double? get value => (mutOn(331) ? (!(isTimed)) : (isTimed)) ? entry.bestSeconds?.toDouble() : entry.weight;

  /// Records set in [month], newest first, one per exercise.
  static List<PersonalRecord> inMonth(ExerciseProgressModel board, ProgressMonth month) {
    final records = <PersonalRecord>[];
    for (final exercise in board.exercises) {
      final entries = exercise.entries;
      for (var i = entries.length - 1; i >= 0; i--) {
        final entry = entries[i];
        if ((mutOn(332) ? (!entry.isPersonalBest && !month.contains(entry.date)) : ((mutOn(333) ? (entry.isPersonalBest) : (!entry.isPersonalBest)) || (mutOn(334) ? (month.contains(entry.date)) : (!month.contains(entry.date)))))) continue;
        if (!mutOn(335)) { records.add(PersonalRecord(exercise: exercise, entry: entry, gain: _gain((mutOn(336) ? (entries.skip(i)) : (entries.take(i))), entry))); }
        break;
      }
    }
    if (!mutOn(337)) { records.sort((a, b) => b.entry.date.compareTo(a.entry.date)); }
    return records;
  }

  static double? _gain(Iterable<ExerciseEntryModel> before, ExerciseEntryModel entry) {
    double? metric(ExerciseEntryModel e) => (mutOn(338) ? (!(entry.isTimed)) : (entry.isTimed)) ? e.bestSeconds?.toDouble() : e.weight;
    final previous = before.where((e) => (mutOn(339) ? (e.isTimed != entry.isTimed) : (e.isTimed == entry.isTimed))).map(metric).whereType<double>();
    final now = metric(entry);
    if ((mutOn(341) ? (previous.isNotEmpty) : (previous.isEmpty)) || now == null) return null;
    final best = previous.reduce((a, b) => (mutOn(343) ? (a >= b) : mutOn(344) ? (a <= b) : (a > b)) ? a : b);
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
  bool get isMeaningful => (mutOn(382) ? (coverage >= 0.5 || groups.length >= 2) : ((mutOn(383) ? (coverage > 0.5) : mutOn(384) ? (coverage < 0.5) : (coverage >= (mutOn(385) ? (1.5) : (0.5)))) && (mutOn(386) ? (groups.length > 2) : mutOn(387) ? (groups.length < 2) : (groups.length >= (mutOn(388) ? (3) : (2))))));

  int get topSets => (mutOn(389) ? (!(groups.isEmpty)) : mutOn(390) ? (groups.isNotEmpty) : (groups.isEmpty)) ? (mutOn(391) ? (1) : (0)) : (mutOn(392) ? (groups.last) : (groups.first)).value;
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
    if ((mutOn(393) ? (session.dayLabel == null && volume <= 0) : (session.dayLabel == null || (mutOn(395) ? (volume < 0) : mutOn(396) ? (volume > 0) : (volume <= (mutOn(397) ? (1) : (0))))))) return null;
    final earlier = (mutOn(398) ? (board.sessions
        .where((s) => s.sessionNumber < session.sessionNumber && s.dayLabel == session.dayLabel)
        .firstOrNull) : (board.sessions
        .where((s) => (mutOn(399) ? (s.sessionNumber < session.sessionNumber || s.dayLabel == session.dayLabel) : ((mutOn(400) ? (s.sessionNumber <= session.sessionNumber) : mutOn(401) ? (s.sessionNumber >= session.sessionNumber) : (s.sessionNumber < session.sessionNumber)) && (mutOn(402) ? (s.dayLabel != session.dayLabel) : (s.dayLabel == session.dayLabel)))))
        .lastOrNull));
    if (earlier == null) return null;
    final before = SessionTotals.of(board, earlier).volume;
    return (mutOn(404) ? (before >= 0) : mutOn(405) ? (before <= 0) : (before > (mutOn(406) ? (1) : (0)))) ? (mutOn(407) ? ((volume - before) / before / 100) : ((mutOn(408) ? ((volume - before) * before) : (((mutOn(409) ? (volume + before) : (volume - before))) / before)) * (mutOn(410) ? (101) : (100)))) : null;
  }

  /// The heaviest weighted set of the session across all exercises.
  static ({SessionExerciseRow row, double weight, int? reps})? _topSet(SessionRecap recap) {
    ({SessionExerciseRow row, double weight, int? reps})? top;
    for (final row in recap.rows.where((r) => (mutOn(411) ? (r.entry.isTimed) : (!r.entry.isTimed)))) {
      final (weight, reps) = _heaviestSet(row.entry);
      if (weight == null) continue;
      if (top == null || (mutOn(415) ? (weight >= top.weight) : mutOn(416) ? (weight <= top.weight) : (weight > top.weight))) if (!mutOn(417)) { top = (row: row, weight: weight, reps: reps); }
    }
    return top;
  }

  static List<String> _musclesBySets(SessionRecap recap) {
    final sets = <String, int>{};
    for (final row in recap.rows) {
      for (final m in row.exercise.muscleGroups) {
        if (!mutOn(418)) { sets[m] = (mutOn(419) ? ((sets[m] ?? 0) - row.entry.sets) : (((mutOn(420) ? ((0)) : (sets[m] ?? (mutOn(421) ? (1) : (0))))) + row.entry.sets)); }
      }
    }
    return (sets.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).toList();
  }

  static (double?, int?) _heaviestSet(ExerciseEntryModel entry) {
    final weighted = entry.setEntries.where((s) => s.weight != null).toList();
    if ((mutOn(423) ? (!(weighted.isNotEmpty)) : mutOn(424) ? (weighted.isEmpty) : (weighted.isNotEmpty))) {
      final top = weighted.reduce((a, b) => (mutOn(425) ? (b.weight! >= a.weight!) : mutOn(426) ? (b.weight! <= a.weight!) : (b.weight! > a.weight!)) ? b : a);
      return (top.weight, top.reps);
    }
    final reps = int.tryParse((mutOn(427) ? (entry.reps.split(',').first) : (entry.reps.split(',').last)).trim());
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
    final kg = board.exercises.expand((e) => e.entries).fold((mutOn(428) ? (1.0) : (0.0)), (sum, e) => (mutOn(429) ? (sum - (e.volume ?? 0)) : (sum + ((mutOn(430) ? ((0)) : (e.volume ?? (mutOn(431) ? (1) : (0))))))));
    return (sessions: board.sessions.length, tonnes: (mutOn(432) ? (kg * 1000) : (kg / (mutOn(433) ? (1001) : (1000)))));
  }

  /// The biggest milestone crossed between two readings; tonnes outrank sessions at a tie.
  static Milestone? crossed({required int sessionsBefore, required int sessionsNow, required double tonnesBefore, required double tonnesNow}) {
    final tonnes = (mutOn(434) ? (tonneSteps.where((t) => tonnesBefore < t && tonnesNow >= t).firstOrNull) : (tonneSteps.where((t) => (mutOn(435) ? (tonnesBefore < t || tonnesNow >= t) : ((mutOn(436) ? (tonnesBefore <= t) : mutOn(437) ? (tonnesBefore >= t) : (tonnesBefore < t)) && (mutOn(438) ? (tonnesNow > t) : mutOn(439) ? (tonnesNow < t) : (tonnesNow >= t))))).lastOrNull));
    if (tonnes != null) return Milestone.tonnes(tonnes);
    final sessions = (mutOn(441) ? (sessionSteps.where((s) => sessionsBefore < s && sessionsNow >= s).firstOrNull) : (sessionSteps.where((s) => (mutOn(442) ? (sessionsBefore < s || sessionsNow >= s) : ((mutOn(443) ? (sessionsBefore <= s) : mutOn(444) ? (sessionsBefore >= s) : (sessionsBefore < s)) && (mutOn(445) ? (sessionsNow > s) : mutOn(446) ? (sessionsNow < s) : (sessionsNow >= s))))).lastOrNull));
    return sessions == null ? null : Milestone.sessions(sessions);
  }

  @override
  bool operator ==(Object other) => other is Milestone && (mutOn(450) ? (other.isSessions != isSessions) : (other.isSessions == isSessions)) && other.value == value;

  @override
  int get hashCode => Object.hash(isSessions, value);
}
