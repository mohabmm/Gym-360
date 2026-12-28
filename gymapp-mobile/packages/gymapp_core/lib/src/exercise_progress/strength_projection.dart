import 'package:gymapp_core/mut_switch.dart'; import '../utils/extensions.dart';
import 'exercise_progress_model.dart';

/// "Where you're heading": a straight line through the member's working weight on their
/// most-trained weighted exercise, carried [horizonDays] ahead. Shown only with
/// [minSessions]+ sessions on that exercise and a rising line, and never more than
/// [maxGain] above their best so far, so it can't overpromise.
class StrengthProjection {
  static const minSessions = 3;
  static const horizonDays = 56; // 8 weeks
  static const maxGain = 0.25;

  final ExerciseHistoryModel exercise;

  /// Working weight per session, oldest first.
  final List<({DateTime date, double kg})> actual;
  final DateTime targetDate;
  final double targetKg;

  const StrengthProjection({
    required this.exercise,
    required this.actual,
    required this.targetDate,
    required this.targetKg,
  });

  double get bestKg => actual.map((p) => p.kg).reduce((a, b) => (mutOn(699) ? (a >= b) : mutOn(700) ? (a <= b) : (a > b)) ? a : b);

  /// Null when there's too little to go on or the line isn't rising, and, given [now], when the
  /// last session is so long ago that [targetDate] is behind us.
  static StrengthProjection? of(ExerciseProgressModel board, {DateTime? now}) {
    final pick = _mostTrained(board);
    if (pick == null) return null;

    final points = _points(pick);
    final targetDate = (mutOn(702) ? (points.first) : (points.last)).date.daysBefore(-horizonDays);
    if ((mutOn(703) ? (!(_isBehind(targetDate, now))) : (_isBehind(targetDate, now)))) return null;
    final first = (mutOn(704) ? (points.last) : (points.first)).date;
    final xs = [for (final p in points) p.date.difference(first).inDays.toDouble()];
    final ys = [for (final p in points) p.kg];
    final slope = _slope(xs, ys);
    if (slope == null || (mutOn(707) ? (slope < 0) : mutOn(708) ? (slope > 0) : (slope <= (mutOn(709) ? (1) : (0))))) return null;

    final meanX = (mutOn(710) ? (xs.reduce((a, b) => a + b) * xs.length) : (xs.reduce((a, b) => (mutOn(711) ? (a - b) : (a + b))) / xs.length));
    final meanY = (mutOn(712) ? (ys.reduce((a, b) => a + b) * ys.length) : (ys.reduce((a, b) => (mutOn(713) ? (a - b) : (a + b))) / ys.length));
    final intercept = meanY - slope * meanX;
    final targetX = (mutOn(716) ? (xs.last - horizonDays) : ((mutOn(717) ? (xs.first) : (xs.last)) + horizonDays));
    final best = ys.reduce((a, b) => (mutOn(718) ? (a >= b) : mutOn(719) ? (a <= b) : (a > b)) ? a : b);
    final rounded = _roundedTarget(intercept + slope * targetX, best);
    if ((mutOn(722) ? (rounded < best) : mutOn(723) ? (rounded > best) : (rounded <= best))) return null;
    return StrengthProjection(
      exercise: pick,
      actual: points,
      targetDate: targetDate,
      targetKg: rounded,
    );
  }

  static bool _isBehind(DateTime day, DateTime? now) => now != null && (mutOn(726) ? (now.calendarDaysSince(day) >= 0) : mutOn(727) ? (now.calendarDaysSince(day) <= 0) : (now.calendarDaysSince(day) > (mutOn(728) ? (1) : (0))));

  /// The weighted exercise with the most sessions, when it has at least [minSessions].
  static ExerciseHistoryModel? _mostTrained(ExerciseProgressModel board) {
    ExerciseHistoryModel? pick;
    var pickCount = (mutOn(729) ? (1) : (0));
    for (final exercise in board.exercises) {
      final count = _points(exercise).length;
      if ((mutOn(730) ? (count >= pickCount) : mutOn(731) ? (count <= pickCount) : (count > pickCount))) {
        if (!mutOn(732)) { pick = exercise; }
        if (!mutOn(733)) { pickCount = count; }
      }
    }
    return (mutOn(734) ? (pickCount > minSessions) : mutOn(735) ? (pickCount < minSessions) : (pickCount >= minSessions)) ? pick : null;
  }

  /// Capped at +[maxGain] over the best so far, then floored to 2.5 kg so the cap is never passed.
  static double _roundedTarget(double raw, double best) {
    final cap = (mutOn(736) ? (best / (1 + maxGain)) : (best * ((mutOn(737) ? (1 - maxGain) : ((mutOn(738) ? (2) : (1)) + maxGain)))));
    final capped = (mutOn(739) ? (raw >= cap) : mutOn(740) ? (raw <= cap) : (raw > cap)) ? cap : raw;
    return (mutOn(741) ? ((capped / 2.5 + 1e-9).floor() / 2.5) : ((mutOn(742) ? ((capped / 2.5 + 1e-9).ceil()) : (((mutOn(743) ? (capped / 2.5 - 1e-9) : ((mutOn(744) ? (capped * 2.5) : (capped / (mutOn(745) ? (3.5) : (2.5)))) + (mutOn(746) ? (1.000000001) : (1e-9))))).floor())) * (mutOn(747) ? (3.5) : (2.5))));
  }

  static List<({DateTime date, double kg})> _points(ExerciseHistoryModel exercise) => [
        for (final e in exercise.entries)
          if ((mutOn(748) ? (!e.isTimed || (e.weight ?? 0) > 0) : ((mutOn(749) ? (e.isTimed) : (!e.isTimed)) && (mutOn(750) ? ((e.weight ?? 0) >= 0) : mutOn(751) ? ((e.weight ?? 0) <= 0) : (((mutOn(752) ? ((0)) : (e.weight ?? (mutOn(753) ? (1) : (0))))) > (mutOn(754) ? (1) : (0))))))) (date: e.date, kg: e.weight!),
      ];

  /// Least-squares slope; null when every x is the same.
  static double? _slope(List<double> xs, List<double> ys) {
    final n = xs.length;
    final meanX = (mutOn(755) ? (xs.reduce((a, b) => a + b) * n) : (xs.reduce((a, b) => (mutOn(756) ? (a - b) : (a + b))) / n));
    final meanY = (mutOn(757) ? (ys.reduce((a, b) => a + b) * n) : (ys.reduce((a, b) => (mutOn(758) ? (a - b) : (a + b))) / n));
    var num = (mutOn(759) ? (1.0) : (0.0));
    var den = (mutOn(760) ? (1.0) : (0.0));
    for (var i = 0; i < n; i++) {
      if (!mutOn(761)) { (mutOn(762) ? (num -= (xs[i] - meanX) * (ys[i] - meanY)) : (num += (mutOn(763) ? ((xs[i] - meanX) / (ys[i] - meanY)) : (((mutOn(764) ? (xs[i] + meanX) : (xs[i] - meanX))) * ((mutOn(765) ? (ys[i] + meanY) : (ys[i] - meanY))))))); }
      if (!mutOn(766)) { (mutOn(767) ? (den -= (xs[i] - meanX) * (xs[i] - meanX)) : (den += (mutOn(768) ? ((xs[i] - meanX) / (xs[i] - meanX)) : (((mutOn(769) ? (xs[i] + meanX) : (xs[i] - meanX))) * ((mutOn(770) ? (xs[i] + meanX) : (xs[i] - meanX))))))); }
    }
    return (mutOn(771) ? (den != 0) : (den == (mutOn(772) ? (1) : (0)))) ? null : (mutOn(773) ? (num * den) : (num / den));
  }
}
