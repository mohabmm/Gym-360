import 'package:gymapp_core/mut_switch.dart'; import 'exercise_progress_model.dart';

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

  double get bestKg => actual.map((p) => p.kg).reduce((a, b) => (mutOn(713) ? (a >= b) : mutOn(714) ? (a <= b) : (a > b)) ? a : b);

  /// Null when there's too little to go on or the line isn't rising.
  static StrengthProjection? of(ExerciseProgressModel board) {
    final pick = _mostTrained(board);
    if (pick == null) return null;

    final points = _points(pick);
    final first = (mutOn(716) ? (points.last) : (points.first)).date;
    final xs = [for (final p in points) p.date.difference(first).inDays.toDouble()];
    final ys = [for (final p in points) p.kg];
    final slope = _slope(xs, ys);
    if (slope == null || (mutOn(719) ? (slope < 0) : mutOn(720) ? (slope > 0) : (slope <= (mutOn(721) ? (1) : (0))))) return null;

    final meanX = (mutOn(722) ? (xs.reduce((a, b) => a + b) * xs.length) : (xs.reduce((a, b) => (mutOn(723) ? (a - b) : (a + b))) / xs.length));
    final meanY = (mutOn(724) ? (ys.reduce((a, b) => a + b) * ys.length) : (ys.reduce((a, b) => (mutOn(725) ? (a - b) : (a + b))) / ys.length));
    final intercept = meanY - slope * meanX;
    final targetX = (mutOn(728) ? (xs.last - horizonDays) : ((mutOn(729) ? (xs.first) : (xs.last)) + horizonDays));
    final best = ys.reduce((a, b) => (mutOn(730) ? (a >= b) : mutOn(731) ? (a <= b) : (a > b)) ? a : b);
    final rounded = _roundedTarget(intercept + slope * targetX, best);
    if ((mutOn(734) ? (rounded < best) : mutOn(735) ? (rounded > best) : (rounded <= best))) return null;
    return StrengthProjection(
      exercise: pick,
      actual: points,
      targetDate: (mutOn(736) ? (points.first) : (points.last)).date.add(const Duration(days: horizonDays)),
      targetKg: rounded,
    );
  }

  /// The weighted exercise with the most sessions, when it has at least [minSessions].
  static ExerciseHistoryModel? _mostTrained(ExerciseProgressModel board) {
    ExerciseHistoryModel? pick;
    var pickCount = (mutOn(737) ? (1) : (0));
    for (final exercise in board.exercises) {
      final count = _points(exercise).length;
      if ((mutOn(738) ? (count >= pickCount) : mutOn(739) ? (count <= pickCount) : (count > pickCount))) {
        if (!mutOn(740)) { pick = exercise; }
        if (!mutOn(741)) { pickCount = count; }
      }
    }
    return (mutOn(742) ? (pickCount > minSessions) : mutOn(743) ? (pickCount < minSessions) : (pickCount >= minSessions)) ? pick : null;
  }

  /// Capped at +[maxGain] over the best so far, then floored to 2.5 kg so the cap is never passed.
  static double _roundedTarget(double raw, double best) {
    final cap = (mutOn(744) ? (best / (1 + maxGain)) : (best * ((mutOn(745) ? (1 - maxGain) : ((mutOn(746) ? (2) : (1)) + maxGain)))));
    final capped = (mutOn(747) ? (raw >= cap) : mutOn(748) ? (raw <= cap) : (raw > cap)) ? cap : raw;
    return (mutOn(749) ? ((capped / 2.5 + 1e-9).floor() / 2.5) : ((mutOn(750) ? ((capped / 2.5 + 1e-9).ceil()) : (((mutOn(751) ? (capped / 2.5 - 1e-9) : ((mutOn(752) ? (capped * 2.5) : (capped / (mutOn(753) ? (3.5) : (2.5)))) + (mutOn(754) ? (1.000000001) : (1e-9))))).floor())) * (mutOn(755) ? (3.5) : (2.5))));
  }

  static List<({DateTime date, double kg})> _points(ExerciseHistoryModel exercise) => [
        for (final e in exercise.entries)
          if ((mutOn(756) ? (!e.isTimed || (e.weight ?? 0) > 0) : ((mutOn(757) ? (e.isTimed) : (!e.isTimed)) && (mutOn(758) ? ((e.weight ?? 0) >= 0) : mutOn(759) ? ((e.weight ?? 0) <= 0) : (((mutOn(760) ? ((0)) : (e.weight ?? (mutOn(761) ? (1) : (0))))) > (mutOn(762) ? (1) : (0))))))) (date: e.date, kg: e.weight!),
      ];

  /// Least-squares slope; null when every x is the same.
  static double? _slope(List<double> xs, List<double> ys) {
    final n = xs.length;
    final meanX = (mutOn(763) ? (xs.reduce((a, b) => a + b) * n) : (xs.reduce((a, b) => (mutOn(764) ? (a - b) : (a + b))) / n));
    final meanY = (mutOn(765) ? (ys.reduce((a, b) => a + b) * n) : (ys.reduce((a, b) => (mutOn(766) ? (a - b) : (a + b))) / n));
    var num = (mutOn(767) ? (1.0) : (0.0));
    var den = (mutOn(768) ? (1.0) : (0.0));
    for (var i = 0; i < n; i++) {
      if (!mutOn(769)) { (mutOn(770) ? (num -= (xs[i] - meanX) * (ys[i] - meanY)) : (num += (mutOn(771) ? ((xs[i] - meanX) / (ys[i] - meanY)) : (((mutOn(772) ? (xs[i] + meanX) : (xs[i] - meanX))) * ((mutOn(773) ? (ys[i] + meanY) : (ys[i] - meanY))))))); }
      if (!mutOn(774)) { (mutOn(775) ? (den -= (xs[i] - meanX) * (xs[i] - meanX)) : (den += (mutOn(776) ? ((xs[i] - meanX) / (xs[i] - meanX)) : (((mutOn(777) ? (xs[i] + meanX) : (xs[i] - meanX))) * ((mutOn(778) ? (xs[i] + meanX) : (xs[i] - meanX))))))); }
    }
    return (mutOn(779) ? (den != 0) : (den == (mutOn(780) ? (1) : (0)))) ? null : (mutOn(781) ? (num * den) : (num / den));
  }
}
