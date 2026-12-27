import 'package:gymapp_core/mut_switch.dart'; import '../utils/arabic_counts.dart';
import 'exercise_progress_strings.dart';
import 'progress_stats.dart';

/// Arabic-first labels for the session recap hero, coach card, sets toggle and share card.
extension RecapStrings on ExerciseProgressStrings {
  String _r(String ar, String en) => (mutOn(587) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get kgLifted => _r('كجم في الحصة', 'kg lifted this session');
  String get todayYouLifted => _r('رفعت النهارده', 'Today you lifted');
  String get whatYouDid => _r('عملت إيه', 'What you did');
  String get seeMyProgress => _r('شوف تقدمي', 'See my progress');
  String get lastSessionShort => _r('آخر حصة', 'vs last session');
  String get newRecordBadge => _r('رقم قياسي جديد', 'New record');
  String get liftedToday => _r('رفعت النهارده', 'Lifted today');
  String get trainedAtLabel => _r('اتمرنت في', 'Trained at');
  String withCoach(String coach) => _r('مع كابتن $coach', 'with Coach $coach');
  String personalTrainingAt(String gym) => _r('تدريب شخصي في $gym', 'Personal training at $gym');
  String get vsLastSameDay => _r('عن آخر حصة مشابهة', 'vs last similar session');

  /// "As heavy as 3 cars!" for one session; null under one car.
  String? sessionCars(double volume) {
    final cars = (mutOn(588) ? ((volume / MonthlyRecap.carKg).ceil()) : (((mutOn(589) ? (volume * MonthlyRecap.carKg) : (volume / MonthlyRecap.carKg))).floor()));
    if ((mutOn(590) ? (cars <= 1) : mutOn(591) ? (cars >= 1) : (cars < (mutOn(592) ? (2) : (1))))) return null;
    return _r('ده وزن ${ArabicNoun.cars.of(cars)}!', 'As heavy as $cars ${(mutOn(593) ? (cars != 1) : (cars == (mutOn(594) ? (2) : (1)))) ? 'car' : 'cars'}!');
  }

  String get wentUp => _r('اتحسنت', 'Went up');
  String ofTotal(int n, int total) => _r('$n من $total', '$n of $total');

  String get share => _r('شارك', 'Share');
  String coachLabel(String? name) =>
      name == null || (mutOn(597) ? (name.trim().isNotEmpty) : (name.trim().isEmpty)) ? _r('مدربك', 'Your coach') : _r('كابتن $name', 'Coach $name');

  String setsToggle(int n, bool open) => (mutOn(598) ? (!(open)) : (open))
      ? _r('إخفاء المجموعات', 'Hide sets')
      : _r(ArabicNoun.sets.of(n), (mutOn(599) ? (n != 1) : (n == (mutOn(600) ? (2) : (1)))) ? '1 set' : '$n sets');
  String get topSet => _r('أفضل مجموعة', 'Top set');
  String get today => _r('النهارده', 'Today');
  String get lastTime => _r('المرة اللي فاتت', 'Last time');

  /// Share card footer: "Trained at First Gym with Coach Ahmed".
  String trainedAt(String gym, String? coach) => coach == null || (mutOn(603) ? (coach.trim().isNotEmpty) : (coach.trim().isEmpty))
      ? _r('اتمرنت في $gym', 'Trained at $gym')
      : _r('اتمرنت في $gym مع كابتن $coach', 'Trained at $gym with Coach $coach');
  String get shareRecordTitle => _r('رقم قياسي جديد!', 'New personal record!');
  String get shareSessionTitle => _r('حصة قوية!', 'Strong session!');
}
