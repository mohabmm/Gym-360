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

  // "12 أسابيع", "25 حصص مع مدربك!", "1 أرقام قياسية جديدة": one plural for every number.
  test('my progress counts weeks, cars, records and sessions in the right Arabic form', () {
    const s = ExerciseProgressStrings(true);

    expect([1, 2, 4, 12].map(s.bestStreak), [
      'أفضل سلسلة: أسبوع واحد',
      'أفضل سلسلة: أسبوعين',
      'أفضل سلسلة: 4 أسابيع',
      'أفضل سلسلة: 12 أسبوع',
    ]);
    expect([1, 4, 12].map(s.weeks), ['أسبوع', 'أسابيع', 'أسبوع'], reason: 'the word under the number on the streak tile');
    expect([1, 2, 5, 12].map((n) => s.carsLine(n, ProgressAudience.member)), [
      'رفعت ما يعادل عربية واحدة الشهر ده!',
      'رفعت ما يعادل عربيتين الشهر ده!',
      'رفعت ما يعادل 5 عربيات الشهر ده!',
      'رفعت ما يعادل 12 عربية الشهر ده!',
    ]);
    expect([1, 2, 3, 11].map(s.recordsTitle), ['رقم قياسي جديد', 'رقمين قياسيين جديدين', '3 أرقام قياسية جديدة', '11 رقم قياسي جديد']);
    expect([1, 5, 25].map((n) => s.milestoneTitle(Milestone.sessions(n))), ['أول حصة مع مدربك!', '5 حصص مع مدربك!', '25 حصة مع مدربك!']);
    expect([1, 2, 3].map(s.sessionsLeft), ['باقي حصة واحدة في باقتك', 'باقي حصتين في باقتك', 'باقي 3 حصص في باقتك']);
  });

  test('a session and its exercises are counted in the right Arabic form', () {
    const s = ExerciseProgressStrings(true);

    expect([1, 2, 4, 12].map(s.exercisesCount), ['تمرين واحد', 'تمرينين', '4 تمارين', '12 تمرين']);
    expect([1, 2, 4, 12].map((n) => s.setsToggle(n, false)), ['مجموعة واحدة', 'مجموعتين', '4 مجموعات', '12 مجموعة']);
    expect([1, 4, 12].map((n) => s.delta(ExerciseDelta(reps: n))), ['+1 عدة', '+4 عدات', '+12 عدة']);
    expect([2, 3, 12].map((n) => s.freeLeft(ExerciseProgressSummaryModel(trialSessionsTotal: n))),
        ['باقي حصتين مجانيتين', 'باقي 3 حصص مجانية', 'باقي 12 حصة مجانية']);
  });

  test('the goal headline counts the exercises out of twelve as «تمرين», for the member and the coach', () {
    const insight = BoardInsight(lead: ExerciseLead.weight, improved: 4, comparable: 12, targetsHit: 1);

    expect(const ExerciseProgressStrings(true).headline(insight), 'أصبحت أقوى في 4 من 12 تمرين');
    expect(const CoachBoardStrings(true).headline(insight), 'العميل أصبح أقوى في 4 من 12 تمرين');
    expect([1, 2, 5].map(const ExerciseProgressStrings(true).targetsHit), ['حققت هدف واحد للمدرب', 'حققت هدفين للمدرب', 'حققت 5 أهداف للمدرب']);
  });
}
