import '../utils/arabic_counts.dart';
import 'exercise_progress_strings.dart';
import 'progress_amounts.dart';

/// Arabic-first labels for one session on "My Progress": its card in the feed and its sets against last time.
extension SessionDetailStrings on ExerciseProgressStrings {
  String _d(String ar, String en) => isArabic ? ar : en;

  String get volume => _d('إجمالي الوزن', 'Volume');
  String get topSet => _d('أقوى مجموعة', 'Top set');
  String get coachEffort => _d('تقييم المدرب', 'Coach effort');

  /// "▲ 8% vs last Push Day"
  String vsLastDay(double pct, String? label) {
    final day = dayLabel(label);
    return pct.round() == 0 ? _d('زي آخر $day', 'Same as last $day') : '${percentChange(pct)} ${_d('عن آخر $day', 'vs last $day')}';
  }

  String get setColumn => _d('مجموعة', 'SET');
  String get thisTimeColumn => _d('الحصة دي', 'THIS TIME');
  String get lastTimeColumn => _d('المرة اللي فاتت', 'LAST TIME');
  String get newPersonalRecord => _d('رقم قياسي جديد', 'NEW PERSONAL RECORD');
  String previousBest(String value) => _d('أفضل رقم سابق: $value', 'Previous best: $value');
  String get coachRecap => _d('ملخص المدرب', "COACH'S RECAP");
  String get nextSessionFocus => _d('تركيز الحصة الجاية', 'NEXT SESSION FOCUS');
  String trendOver(int n) => _d('أقوى مجموعة · آخر ${sessionsAr(n)}', 'Top set · last $n sessions');
  String effortOutOf(int rating) => '$rating/5';
  String get sessionLength => _d('المدة', 'Time');
  String get sets => _d('المجموعات', 'Sets');
  String get byCoach => _d('من المدرب', 'by coach');
}
