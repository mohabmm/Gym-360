import '../utils/arabic_counts.dart';
import 'exercise_progress_strings.dart';
import 'progress_strings.dart';

/// What is counted on "My Progress" (weeks, days, sessions, records), each in its right Arabic form.
extension ProgressCounts on ExerciseProgressStrings {
  String _c(String ar, String en) => isArabic ? ar : en;

  String weeks(int n) => _c(ArabicNoun.weeks.beside(n), n == 1 ? 'week' : 'weeks');
  /// The number and the word beside it; one and two weeks are a word of their own in Arabic.
  (String, String?) streakTile(int n) =>
      isArabic && (n == 1 || n == 2) ? (ArabicNoun.weeks.of(n), null) : ('$n', weeks(n));

  String bestStreak(int n) => _c('أفضل سلسلة: ${ArabicNoun.weeks.of(n)}', 'Best ever: $n ${weeks(n)}');

  String carsLine(int cars, ProgressAudience a) => a == ProgressAudience.member
      ? _c('رفعت ما يعادل ${ArabicNoun.cars.of(cars)} الشهر ده!', "That's $cars ${cars == 1 ? 'car' : 'cars'} lifted this month!")
      : _c('العميل رفع ما يعادل ${ArabicNoun.cars.of(cars)} الشهر ده', 'Your client lifted $cars ${cars == 1 ? 'car' : 'cars'} worth this month');

  /// "يوم تمرين واحد", "يومين تمرين", "5 أيام تمرين", "12 يوم تمرين".
  String trainedDays(int n) => _c(_trainedDaysAr(n), n == 1 ? '1 training day' : '$n training days');

  static String _trainedDaysAr(int n) => switch (n) {
        0 => 'مفيش أيام تمرين',
        1 => 'يوم تمرين واحد',
        2 => 'يومين تمرين',
        _ => '$n ${n <= 10 ? 'أيام' : 'يوم'} تمرين',
      };

  String recordsTitle(int n) => _c(ArabicNoun.newRecords.of(n), n == 1 ? '1 new personal record' : '$n new personal records');

  String sessionsCount(int n) => _c(sessionsAr(n), n == 1 ? '1 session' : '$n sessions');

  String get newPrBadge => _c('رقم قياسي', 'NEW PR');
  String prsBadge(int n) => n == 1 ? newPrBadge : _c(ArabicNoun.records.of(n), '$n PRs');
}
