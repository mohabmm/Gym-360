import '../utils/extensions.dart';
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

  double get bestKg => actual.map((p) => p.kg).reduce((a, b) => a > b ? a : b);

  /// Null when there's too little to go on or the line isn't rising, and, given [now], when the
  /// last session is so long ago that [targetDate] is behind us.
  static StrengthProjection? of(ExerciseProgressModel board, {DateTime? now}) {
    final pick = _mostTrained(board);
    if (pick == null) return null;

    final points = _points(pick);
    final targetDate = points.last.date.daysBefore(-horizonDays);
    if (_isBehind(targetDate, now)) return null;
    final first = points.first.date;
    final xs = [for (final p in points) p.date.difference(first).inDays.toDouble()];
    final ys = [for (final p in points) p.kg];
    final slope = _slope(xs, ys);
    if (slope == null || slope <= 0) return null;

    final meanX = xs.reduce((a, b) => a + b) / xs.length;
    final meanY = ys.reduce((a, b) => a + b) / ys.length;
    final intercept = meanY - slope * meanX;
    final targetX = xs.last + horizonDays;
    final best = ys.reduce((a, b) => a > b ? a : b);
    final rounded = _roundedTarget(intercept + slope * targetX, best);
    if (rounded <= best) return null;
    return StrengthProjection(
      exercise: pick,
      actual: points,
      targetDate: targetDate,
      targetKg: rounded,
    );
  }

  static bool _isBehind(DateTime day, DateTime? now) => now != null && now.calendarDaysSince(day) > 0;

  /// The weighted exercise with the most sessions, when it has at least [minSessions].
  static ExerciseHistoryModel? _mostTrained(ExerciseProgressModel board) {
    ExerciseHistoryModel? pick;
    var pickCount = 0;
    for (final exercise in board.exercises) {
      final count = _points(exercise).length;
      if (count > pickCount) {
        pick = exercise;
        pickCount = count;
      }
    }
    return pickCount >= minSessions ? pick : null;
  }

  /// Capped at +[maxGain] over the best so far, then floored to 2.5 kg so the cap is never passed.
  static double _roundedTarget(double raw, double best) {
    final cap = best * (1 + maxGain);
    final capped = raw > cap ? cap : raw;
    return (capped / 2.5 + 1e-9).floor() * 2.5;
  }

  static List<({DateTime date, double kg})> _points(ExerciseHistoryModel exercise) => [
        for (final e in exercise.entries)
          if (!e.isTimed && (e.weight ?? 0) > 0) (date: e.date, kg: e.weight!),
      ];

  /// Least-squares slope; null when every x is the same.
  static double? _slope(List<double> xs, List<double> ys) {
    final n = xs.length;
    final meanX = xs.reduce((a, b) => a + b) / n;
    final meanY = ys.reduce((a, b) => a + b) / n;
    var num = 0.0;
    var den = 0.0;
    for (var i = 0; i < n; i++) {
      num += (xs[i] - meanX) * (ys[i] - meanY);
      den += (xs[i] - meanX) * (xs[i] - meanX);
    }
    return den == 0 ? null : num / den;
  }
}
