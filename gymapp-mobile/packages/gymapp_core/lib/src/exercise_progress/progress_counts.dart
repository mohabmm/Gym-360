import '../utils/arabic_counts.dart';
import 'exercise_progress_strings.dart';
import 'progress_strings.dart';

/// How many of something there are.
typedef HowMany = int;

/// The same words in the two languages of the app.
typedef ArabicText = String;
typedef EnglishText = String;

/// What is counted on "My Progress" (weeks, days, sessions, records), each in its right Arabic form.
extension ProgressCounts on ExerciseProgressStrings {
  String _c(ArabicText ar, EnglishText en) => isArabic ? ar : en;

  String weeks(HowMany n) => _c(ArabicNoun.weeks.beside(n), n == 1 ? 'week' : 'weeks');
  /// The number and the word beside it; one and two weeks are a word of their own in Arabic.
  (String, String?) streakTile(HowMany n) =>
      isArabic && (n == 1 || n == 2) ? (ArabicNoun.weeks.of(n), null) : ('$n', weeks(n));

  String bestStreak(HowMany n) => _c('أفضل سلسلة: ${ArabicNoun.weeks.of(n)}', 'Best ever: $n ${weeks(n)}');

  String carsLine(HowMany cars, ProgressAudience a) => a == ProgressAudience.member
      ? _c('رفعت ما يعادل ${ArabicNoun.cars.of(cars)} الشهر ده!', "That's $cars ${cars == 1 ? 'car' : 'cars'} lifted this month!")
      : _c('العميل رفع ما يعادل ${ArabicNoun.cars.of(cars)} الشهر ده', 'Your client lifted $cars ${cars == 1 ? 'car' : 'cars'} worth this month');

  /// "يوم تمرين واحد", "يومين تمرين", "5 أيام تمرين", "12 يوم تمرين".
  String trainedDays(HowMany n) => _c(_trainedDaysAr(n), n == 1 ? '1 training day' : '$n training days');

  static String _trainedDaysAr(HowMany n) => switch (n) {
        0 => 'مفيش أيام تمرين',
        1 => 'يوم تمرين واحد',
        2 => 'يومين تمرين',
        _ => '$n ${n <= 10 ? 'أيام' : 'يوم'} تمرين',
      };

  String recordsTitle(HowMany n) => _c(ArabicNoun.newRecords.of(n), n == 1 ? '1 new personal record' : '$n new personal records');

  String sessionsCount(HowMany n) => _c(sessionsAr(n), n == 1 ? '1 session' : '$n sessions');

  String get newPrBadge => _c('رقم قياسي', 'NEW PR');
  String prsBadge(HowMany n) => n == 1 ? newPrBadge : _c(ArabicNoun.records.of(n), '$n PRs');
}
