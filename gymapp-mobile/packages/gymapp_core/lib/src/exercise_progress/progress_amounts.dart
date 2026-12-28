import '../utils/arabic_counts.dart';
import 'exercise_progress_strings.dart';

/// How amounts are written on "My Progress": percent, kilos, time and a set's weight and reps.
extension ProgressAmounts on ExerciseProgressStrings {
  String percentChange(double pct) => '${pct > 0 ? '▲' : '▼'} ${pct.abs().round()}%';

  /// "18,420"
  String thousands(double v) {
    final s = v.round().toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return out.toString();
  }

  /// "11h 40m" / "11 س 40 د", and whole hours alone: "5h" / "5 ساعات"
  String hoursMinutes(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return isArabic ? '$m د' : '${m}m';
    if (m == 0) return isArabic ? ArabicNoun.hours.of(h) : '${h}h';
    return isArabic ? '$h س $m د' : '${h}h ${m}m';
  }

  String minutesShort(int minutes) => isArabic ? '$minutes دقيقة' : '$minutes min';

  String averagePerSession(int minutes, int sessions) {
    final average = (minutes / sessions).round();
    return isArabic ? 'متوسط $average دقيقة للحصة' : 'Avg $average min / session';
  }

  /// One set everywhere: "10×60", its reps and then its kilos. On an Arabic screen two bare numbers
  /// around a "×" swap places, so the pair is kept together left to right there.
  String repsByKilos(int reps, double weight) {
    final pair = '$reps×${number(weight)}';
    return isArabic ? '\u2066$pair\u2069' : pair;
  }

  /// The heaviest set, "6×80", or its kilos alone when nobody wrote the reps.
  String topSetValue(double weight, int? reps) => reps == null ? kg(weight) : repsByKilos(reps, weight);

  /// "6×80 kg": the same with its unit, for a line that stands on its own.
  String topSetWithUnit(double weight, int? reps) =>
      reps == null ? kg(weight) : '${repsByKilos(reps, weight)} ${isArabic ? 'كجم' : 'kg'}';
}
