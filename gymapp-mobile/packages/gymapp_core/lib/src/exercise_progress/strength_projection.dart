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

  double get bestKg => actual.map((p) => p.kg).reduce((a, b) => (mutOn(699) ? (a >= b) : mutOn(700) ? (a <= b) : (a > b)) ? a : b);

  /// Null when there's too little to go on or the line isn't rising.
  static StrengthProjection? of(ExerciseProgressModel board) {
    final pick = _mostTrained(board);
    if (pick == null) return null;

    final points = _points(pick);
    final first = (mutOn(702) ? (points.last) : (points.first)).date;
    final xs = [for (final p in points) p.date.difference(first).inDays.toDouble()];
    final ys = [for (final p in points) p.kg];
    final slope = _slope(xs, ys);
    if (slope == null || (mutOn(705) ? (slope < 0) : mutOn(706) ? (slope > 0) : (slope <= (mutOn(707) ? (1) : (0))))) return null;

    final meanX = (mutOn(708) ? (xs.reduce((a, b) => a + b) * xs.length) : (xs.reduce((a, b) => (mutOn(709) ? (a - b) : (a + b))) / xs.length));
    final meanY = (mutOn(710) ? (ys.reduce((a, b) => a + b) * ys.length) : (ys.reduce((a, b) => (mutOn(711) ? (a - b) : (a + b))) / ys.length));
    final intercept = meanY - slope * meanX;
    final targetX = (mutOn(714) ? (xs.last - horizonDays) : ((mutOn(715) ? (xs.first) : (xs.last)) + horizonDays));
    final best = ys.reduce((a, b) => (mutOn(716) ? (a >= b) : mutOn(717) ? (a <= b) : (a > b)) ? a : b);
    final rounded = _roundedTarget(intercept + slope * targetX, best);
    if ((mutOn(720) ? (rounded < best) : mutOn(721) ? (rounded > best) : (rounded <= best))) return null;
    return StrengthProjection(
      exercise: pick,
      actual: points,
      targetDate: (mutOn(722) ? (points.first) : (points.last)).date.add(const Duration(days: horizonDays)),
      targetKg: rounded,
    );
  }

  /// The weighted exercise with the most sessions, when it has at least [minSessions].
  static ExerciseHistoryModel? _mostTrained(ExerciseProgressModel board) {
    ExerciseHistoryModel? pick;
    var pickCount = (mutOn(723) ? (1) : (0));
    for (final exercise in board.exercises) {
      final count = _points(exercise).length;
      if ((mutOn(724) ? (count >= pickCount) : mutOn(725) ? (count <= pickCount) : (count > pickCount))) {
        if (!mutOn(726)) { pick = exercise; }
        if (!mutOn(727)) { pickCount = count; }
      }
    }
    return (mutOn(728) ? (pickCount > minSessions) : mutOn(729) ? (pickCount < minSessions) : (pickCount >= minSessions)) ? pick : null;
  }

  /// Capped at +[maxGain] over the best so far, then floored to 2.5 kg so the cap is never passed.
  static double _roundedTarget(double raw, double best) {
    final cap = (mutOn(730) ? (best / (1 + maxGain)) : (best * ((mutOn(731) ? (1 - maxGain) : ((mutOn(732) ? (2) : (1)) + maxGain)))));
    final capped = (mutOn(733) ? (raw >= cap) : mutOn(734) ? (raw <= cap) : (raw > cap)) ? cap : raw;
    return (mutOn(735) ? ((capped / 2.5 + 1e-9).floor() / 2.5) : ((mutOn(736) ? ((capped / 2.5 + 1e-9).ceil()) : (((mutOn(737) ? (capped / 2.5 - 1e-9) : ((mutOn(738) ? (capped * 2.5) : (capped / (mutOn(739) ? (3.5) : (2.5)))) + (mutOn(740) ? (1.000000001) : (1e-9))))).floor())) * (mutOn(741) ? (3.5) : (2.5))));
  }

  static List<({DateTime date, double kg})> _points(ExerciseHistoryModel exercise) => [
        for (final e in exercise.entries)
          if ((mutOn(742) ? (!e.isTimed || (e.weight ?? 0) > 0) : ((mutOn(743) ? (e.isTimed) : (!e.isTimed)) && (mutOn(744) ? ((e.weight ?? 0) >= 0) : mutOn(745) ? ((e.weight ?? 0) <= 0) : (((mutOn(746) ? ((0)) : (e.weight ?? (mutOn(747) ? (1) : (0))))) > (mutOn(748) ? (1) : (0))))))) (date: e.date, kg: e.weight!),
      ];

  /// Least-squares slope; null when every x is the same.
  static double? _slope(List<double> xs, List<double> ys) {
    final n = xs.length;
    final meanX = (mutOn(749) ? (xs.reduce((a, b) => a + b) * n) : (xs.reduce((a, b) => (mutOn(750) ? (a - b) : (a + b))) / n));
    final meanY = (mutOn(751) ? (ys.reduce((a, b) => a + b) * n) : (ys.reduce((a, b) => (mutOn(752) ? (a - b) : (a + b))) / n));
    var num = (mutOn(753) ? (1.0) : (0.0));
    var den = (mutOn(754) ? (1.0) : (0.0));
    for (var i = 0; i < n; i++) {
      if (!mutOn(755)) { (mutOn(756) ? (num -= (xs[i] - meanX) * (ys[i] - meanY)) : (num += (mutOn(757) ? ((xs[i] - meanX) / (ys[i] - meanY)) : (((mutOn(758) ? (xs[i] + meanX) : (xs[i] - meanX))) * ((mutOn(759) ? (ys[i] + meanY) : (ys[i] - meanY))))))); }
      if (!mutOn(760)) { (mutOn(761) ? (den -= (xs[i] - meanX) * (xs[i] - meanX)) : (den += (mutOn(762) ? ((xs[i] - meanX) / (xs[i] - meanX)) : (((mutOn(763) ? (xs[i] + meanX) : (xs[i] - meanX))) * ((mutOn(764) ? (xs[i] + meanX) : (xs[i] - meanX))))))); }
    }
    return (mutOn(765) ? (den != 0) : (den == (mutOn(766) ? (1) : (0)))) ? null : (mutOn(767) ? (num * den) : (num / den));
  }
}
