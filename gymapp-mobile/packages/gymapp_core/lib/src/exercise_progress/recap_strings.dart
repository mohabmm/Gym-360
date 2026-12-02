import 'exercise_progress_strings.dart';
import 'progress_stats.dart';

/// Arabic-first labels for the session recap hero, coach card, sets toggle and share card.
extension RecapStrings on ExerciseProgressStrings {
  String _r(String ar, String en) => isArabic ? ar : en;

  String get kgLifted => _r('كجم رفعتها في الحصة', 'kg lifted this session');
  String get vsLastSameDay => _r('عن آخر حصة مشابهة', 'vs your last similar session');

  /// "As heavy as 3 cars!" for one session; null under one car.
  String? sessionCars(double volume) {
    final cars = (volume / MonthlyRecap.carKg).floor();
    if (cars < 1) return null;
    return _r('ده وزن $cars ${cars == 1 ? 'عربية' : 'عربيات'}!', 'As heavy as $cars ${cars == 1 ? 'car' : 'cars'}!');
  }

  String get wentUp => _r('اتحسنت', 'Went up');
  String ofTotal(int n, int total) => _r('$n من $total', '$n of $total');

  String get share => _r('شارك', 'Share');
  String coachLabel(String? name) =>
      name == null || name.trim().isEmpty ? _r('مدربك', 'Your coach') : _r('كابتن $name', 'Coach $name');

  String setsToggle(int n, bool open) => open
      ? _r('إخفاء المجموعات', 'Hide sets')
      : _r('$n مجموعات', n == 1 ? '1 set' : '$n sets');
  String get topSet => _r('أفضل مجموعة', 'Top set');
  String get today => _r('النهارده', 'Today');
  String get lastTime => _r('المرة اللي فاتت', 'Last time');

  /// Share card footer: "Trained at First Gym with Coach Ahmed".
  String trainedAt(String gym, String? coach) => coach == null || coach.trim().isEmpty
      ? _r('اتمرنت في $gym', 'Trained at $gym')
      : _r('اتمرنت في $gym مع كابتن $coach', 'Trained at $gym with Coach $coach');
  String get shareRecordTitle => _r('رقم قياسي جديد!', 'New personal record!');
  String get shareSessionTitle => _r('حصة قوية!', 'Strong session!');
}
