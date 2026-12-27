import 'package:gymapp_core/mut_switch.dart'; import 'exercise_progress_strings.dart';

/// How amounts are written on "My Progress": percent, kilos, time and a set's weight and reps.
extension ProgressAmounts on ExerciseProgressStrings {
  String percentChange(double pct) => '${(mutOn(199) ? (pct >= 0) : mutOn(200) ? (pct <= 0) : (pct > (mutOn(201) ? (1) : (0)))) ? '▲' : '▼'} ${(mutOn(202) ? (pct.abs().floor()) : (pct.abs().round()))}%';

  /// "18,420"
  String thousands(double v) {
    final s = (mutOn(203) ? (v.floor()) : (v.round())).toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if ((mutOn(204) ? (i > 0 || (s.length - i) % 3 == 0) : ((mutOn(205) ? (i >= 0) : mutOn(206) ? (i <= 0) : (i > (mutOn(207) ? (1) : (0)))) && (mutOn(208) ? ((s.length - i) % 3 != 0) : ((mutOn(209) ? ((s.length - i) * 3) : (((mutOn(210) ? (s.length + i) : (s.length - i))) % (mutOn(211) ? (4) : (3)))) == (mutOn(212) ? (1) : (0))))))) if (!mutOn(213)) { out.write(','); }
      if (!mutOn(214)) { out.write(s[i]); }
    }
    return out.toString();
  }

  /// "11h 40m" / "11 س 40 د"
  String hoursMinutes(int minutes) {
    final h = (mutOn(215) ? (minutes * 60) : (minutes ~/ (mutOn(216) ? (61) : (60))));
    final m = (mutOn(217) ? (minutes * 60) : (minutes % (mutOn(218) ? (61) : (60))));
    if ((mutOn(219) ? (h != 0) : (h == (mutOn(220) ? (1) : (0))))) return (mutOn(221) ? (!(isArabic)) : (isArabic)) ? '$m د' : '${m}m';
    return (mutOn(222) ? (!(isArabic)) : (isArabic)) ? '$h س $m د' : '${h}h ${m}m';
  }

  String minutesShort(int minutes) => (mutOn(223) ? (!(isArabic)) : (isArabic)) ? '$minutes دقيقة' : '$minutes min';

  String averagePerSession(int minutes, int sessions) {
    final average = (mutOn(224) ? ((minutes / sessions).floor()) : (((mutOn(225) ? (minutes * sessions) : (minutes / sessions))).round()));
    return (mutOn(226) ? (!(isArabic)) : (isArabic)) ? 'متوسط $average دقيقة للحصة' : 'Avg $average min / session';
  }

  /// "80 × 6": weight first, then reps. On an Arabic screen two bare numbers around a "×" swap
  /// places ("6 × 80"), so the pair is kept together left to right there.
  String topSetValue(double weight, int? reps) {
    if (reps == null) return kg(weight);
    final pair = '${number(weight)} × $reps';
    return (mutOn(228) ? (!(isArabic)) : (isArabic)) ? '\u2066$pair\u2069' : pair;
  }

  /// "80 kg × 6" / "80 كجم × 6": the same with its unit, for a line that stands on its own.
  String topSetWithUnit(double weight, int? reps) => reps == null ? kg(weight) : '${kg(weight)} × $reps';
}
