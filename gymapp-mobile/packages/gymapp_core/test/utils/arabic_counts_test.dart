import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  test('Arabic session counts use the right form of the noun', () {
    expect([1, 2, 3, 10, 11, 12].map(sessionsAr), ['حصة واحدة', 'حصتين', '3 حصص', '10 حصص', '11 حصة', '12 حصة']);
  });

  test('weeks, days and exercises follow the same four Arabic forms', () {
    expect([1, 2, 4, 12].map(ArabicNoun.weeks.of), ['أسبوع واحد', 'أسبوعين', '4 أسابيع', '12 أسبوع']);
    expect([1, 2, 3, 11].map(ArabicNoun.days.of), ['يوم واحد', 'يومين', '3 أيام', '11 يوم']);
    expect([1, 2, 5, 14].map(ArabicNoun.exercises.of), ['تمرين واحد', 'تمرينين', '5 تمارين', '14 تمرين']);
  });

  test('a plan reads "أسبوعين" and "يومين في الأسبوع", not "2 أسابيع"', () {
    const s = PlanStrings(true);

    expect((s.weeks(2), s.weeks(12), s.daysPerWeek(2), s.daysPerWeek(4)),
        ('أسبوعين', '12 أسبوع', 'يومين في الأسبوع', '4 أيام في الأسبوع'));
  });

  test('the progress screens count sessions with the right Arabic form', () {
    const s = ExerciseProgressStrings(true);

    expect([1, 2, 4, 12].map(s.sessionsCount), ['حصة واحدة', 'حصتين', '4 حصص', '12 حصة']);
    expect(s.sessionsLogged(4), '4 حصص بتمارين مسجلة');
  });
}
