import 'package:gymapp_core/mut_switch.dart'; import '../utils/arabic_counts.dart';
import 'exercise_progress_strings.dart';
import 'progress_strings.dart';

/// What is counted on "My Progress" (weeks, days, sessions, records), each in its right Arabic form.
extension ProgressCounts on ExerciseProgressStrings {
  String _c(String ar, String en) => (mutOn(230) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String weeks(int n) => _c(ArabicNoun.weeks.beside(n), (mutOn(231) ? (n != 1) : (n == (mutOn(232) ? (2) : (1)))) ? 'week' : 'weeks');
  String bestStreak(int n) => _c('أفضل سلسلة: ${ArabicNoun.weeks.of(n)}', 'Best ever: $n ${weeks(n)}');

  String carsLine(int cars, ProgressAudience a) => (mutOn(233) ? (a != ProgressAudience.member) : (a == ProgressAudience.member))
      ? _c('رفعت ما يعادل ${ArabicNoun.cars.of(cars)} الشهر ده!', "That's $cars ${(mutOn(234) ? (cars != 1) : (cars == (mutOn(235) ? (2) : (1)))) ? 'car' : 'cars'} lifted this month!")
      : _c('العميل رفع ما يعادل ${ArabicNoun.cars.of(cars)} الشهر ده', 'Your client lifted $cars ${(mutOn(236) ? (cars != 1) : (cars == (mutOn(237) ? (2) : (1)))) ? 'car' : 'cars'} worth this month');

  /// "يوم تمرين واحد", "يومين تمرين", "5 أيام تمرين", "12 يوم تمرين".
  String trainedDays(int n) => _c(_trainedDaysAr(n), (mutOn(238) ? (n != 1) : (n == (mutOn(239) ? (2) : (1)))) ? '1 training day' : '$n training days');

  static String _trainedDaysAr(int n) => switch (n) {
        0 => 'مفيش أيام تمرين',
        1 => 'يوم تمرين واحد',
        2 => 'يومين تمرين',
        _ => '$n ${(mutOn(240) ? (n < 10) : mutOn(241) ? (n > 10) : (n <= (mutOn(242) ? (11) : (10)))) ? 'أيام' : 'يوم'} تمرين',
      };

  String recordsTitle(int n) => _c(ArabicNoun.newRecords.of(n), (mutOn(243) ? (n != 1) : (n == (mutOn(244) ? (2) : (1)))) ? '1 new personal record' : '$n new personal records');

  String sessionsCount(int n) => _c(sessionsAr(n), (mutOn(245) ? (n != 1) : (n == (mutOn(246) ? (2) : (1)))) ? '1 session' : '$n sessions');

  String get newPrBadge => _c('رقم قياسي', 'NEW PR');
  String prsBadge(int n) => (mutOn(247) ? (n != 1) : (n == (mutOn(248) ? (2) : (1)))) ? newPrBadge : _c(ArabicNoun.records.of(n), '$n PRs');
}
