import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/core/arabic_counts.dart';
import 'package:gymapp_trainer/features/clients/presentation/widgets/client_profile_labels.dart';
import 'package:gymapp_trainer/features/plans/data/coach_overview.dart';
import 'package:gymapp_trainer/features/plans/presentation/client_plans_strings.dart';
import 'package:gymapp_trainer/features/plans/presentation/trainer_plan_strings.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/record_session/record_session_strings.dart';

void main() {
  test('Arabic counts change the noun with the number', () {
    expect([1, 2, 3, 10, 11].map(daysAr), ['يوم', 'يومين', '3 أيام', '10 أيام', '11 يوم']);
    expect([1, 2, 5, 12].map(clientsAr), ['عميل', 'عميلين', '5 عملاء', '12 عميل']);
    expect([1, 2, 4, 20].map(workoutsAr), ['يوم تمرين', 'يومين تمرين', '4 أيام تمرين', '20 يوم تمرين'],
        reason: '«أرسل · 3 تمارين» on a plan of three days read as three exercises');
  });

  test('sessions left after recording reads in correct Arabic', () {
    const s = RecordSessionStrings(true);

    expect([0, 1, 2, 7, 11].map(s.left), ['مفيش حصص متبقية', 'متبقي حصة واحدة', 'متبقي حصتين', 'متبقي 7 حصص', 'متبقي 11 حصة']);
    expect(const RecordSessionStrings(false).left(7), '7 sessions left');
  });

  test('how long a client has been quiet reads in correct Arabic', () {
    const s = ClientPlansStrings(true);
    CoachClientPlan client(int days, {bool quiet = false}) =>
        CoachClientPlan(traineeId: 'c', planId: 'p', lastWorkoutOn: DateTime(2026, 12, 1), daysSince: days, isInactive: quiet);

    expect(s.activity(client(6, quiet: true)), 'من غير تمرين من 6 أيام');
    expect(s.activity(client(1)), 'آخر تمرين امبارح');
    expect(s.activity(client(2)), 'آخر تمرين من يومين');
    expect(s.whatsAppText(null, client(6, quiet: true)), contains('بقالك 6 أيام من غير تمرين'));
  });

  test('the plan button counts workout days in correct Arabic', () {
    const s = TrainerPlanStrings(true);

    expect([1, 4, 12].map(s.workouts), ['يوم تمرين', '4 أيام تمرين', '12 يوم تمرين']);
  });

  test("a client's level is shown in the coach's language", () {
    expect(fitnessLevelLabel('Intermediate', true), 'متوسط');
    expect(fitnessLevelLabel('Elite', true), 'Elite', reason: 'an unknown value is shown as it came');
  });
}
