import '../utils/arabic_counts.dart';
import 'exercise_progress_strings.dart';
import 'progress_stats.dart';
import 'progress_strings.dart';

/// Arabic-first labels for the session recap hero, coach card, sets toggle and share card.
extension RecapStrings on ExerciseProgressStrings {
  String _r(String ar, String en) => isArabic ? ar : en;

  String get kgLifted => _r('كجم في الحصة', 'kg lifted this session');
  String get thisSessionYouLifted => _r('رفعت في الحصة دي', 'In this session you lifted');
  String get whatYouDid => _r('عملت إيه', 'What you did');
  String get seeMyProgress => _r('شوف تقدمي', 'See my progress');
  String get lastSessionShort => _r('آخر حصة', 'vs last session');
  String get newRecordBadge => _r('رقم قياسي جديد', 'New record');
  String get liftedInSession => _r('رفعت في الحصة', 'Lifted');
  String get trainedAtLabel => _r('اتمرنت في', 'Trained at');
  String withCoach(String coach) => _r('مع كابتن $coach', 'with Coach $coach');
  String personalTrainingAt(String gym) => _r('تدريب شخصي في $gym', 'Personal training at $gym');

  /// "▲ 12% vs last similar session".
  String vsSimilar(double pct) => pct.round() == 0
      ? _r('زي آخر حصة مشابهة', 'Same as last similar session')
      : '${percentChange(pct)} ${_r('عن آخر حصة مشابهة', 'vs last similar session')}';

  /// "As heavy as 3 cars!" for one session; null under one car.
  String? sessionCars(double volume) {
    final cars = (volume / MonthlyRecap.carKg).floor();
    if (cars < 1) return null;
    return _r('ده وزن ${ArabicNoun.cars.of(cars)}!', 'As heavy as $cars ${cars == 1 ? 'car' : 'cars'}!');
  }

  String get wentUp => _r('اتحسنت', 'Went up');
  String ofTotal(int n, int total) => _r('$n من $total', '$n of $total');

  String get share => _r('شارك', 'Share');
  String coachLabel(String? name) =>
      name == null || name.trim().isEmpty ? _r('مدربك', 'Your coach') : _r('كابتن $name', 'Coach $name');

  String setsToggle(int n, bool open) => open
      ? _r('إخفاء المجموعات', 'Hide sets')
      : _r(ArabicNoun.sets.of(n), n == 1 ? '1 set' : '$n sets');
  String get topSet => _r('أفضل مجموعة', 'Top set');
  /// The session being read, which may be weeks old: never "today".
  String get thisSession => _r('الحصة دي', 'This session');
  String get lastTime => _r('المرة اللي فاتت', 'Last time');

  /// Share card footer: "Trained at First Gym with Coach Ahmed".
  String trainedAt(String gym, String? coach) => coach == null || coach.trim().isEmpty
      ? _r('اتمرنت في $gym', 'Trained at $gym')
      : _r('اتمرنت في $gym مع كابتن $coach', 'Trained at $gym with Coach $coach');
  String get shareRecordTitle => _r('رقم قياسي جديد!', 'New personal record!');
  String get shareSessionTitle => _r('حصة قوية!', 'Strong session!');
}
