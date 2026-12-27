import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/assign_workout_screen.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';

/// WorkoutDto as the list endpoint sends it: a count, not the exercises.
Map<String, dynamic> _workout(String id, String nameAr, int exercises) => {
      'id': id,
      'trainerId': kTrainerId,
      'gymId': kGymId,
      'name': 'Workout $id',
      'nameAr': nameAr,
      'description': null,
      'estimatedDurationMinutes': 45,
      'targetMuscleGroups': ['Chest'],
      'isTemplate': false,
      'exerciseCount': exercises,
      'createdAt': '2026-12-01T10:00:00Z',
      'updatedAt': '2026-12-01T10:00:00Z',
    };

/// The coach's workouts, opened for the client from another page.
Future<TestApiClient> _open(WidgetTester tester, List<Map<String, dynamic>> workouts, {bool refuses = false}) async {
  final t = buildTestApiClient();
  t.adapter
    ..onGet(ApiEndpoints.workouts, respond: (_) => t.adapter.ok(workouts))
    ..onPost(ApiEndpoints.assignWorkout,
        respond: (_) => refuses ? t.adapter.error(403, message: 'Not your client.') : t.adapter.created('a1'));
  final coach = (await tester.runAsync(() => signedInCoach(t)))!;
  addTearDown(coach.dispose);
  final start = Builder(
    builder: (context) => TextButton(
      onPressed: () => Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const AssignWorkoutScreen(clientId: kClientId))),
      child: const Text('client page'),
    ),
  );
  await pumpCoachPage(tester, coach, Scaffold(body: start), locale: 'ar');
  await tapAndSettle(tester, find.text('client page'));
  return t;
}

List<Map<String, dynamic>?> _assigned(TestApiClient t) =>
    [for (final r in t.adapter.recorded) if (r.path == ApiEndpoints.assignWorkout) r.bodyAsMap];

void main() {
  final workouts = [_workout('w1', 'صدر', 5), _workout('w2', 'ضهر', 12)];
  const assigned = 'تم تعيين التمرين بنجاح';

  testWidgets('sends the chosen workout for that client from today, says so and goes back', (tester) async {
    final t = await _open(tester, workouts);
    expect(find.text('5 تمارين'), findsOneWidget);
    expect(find.text('12 تمرين'), findsOneWidget);
    await tapAndSettle(tester, find.text('تعيين').last);

    final body = _assigned(t).single!;
    expect((body['clientId'], body['gymId'], body['workoutId']), (kClientId, kGymId, 'w2'));
    expect(body['startDate'], '${DateTime.now().toIso8601String().split('T').first}T00:00:00');
    expect(find.text(assigned), findsOneWidget);
    expect(find.text('client page'), findsOneWidget);
  });

  testWidgets('a workout the server refused is not called assigned, and the list stays', (tester) async {
    await _open(tester, workouts, refuses: true);
    await tapAndSettle(tester, find.text('تعيين').first);

    expect(find.text('حصلت مشكلة. جرّب تاني.'), findsOneWidget);
    expect(find.text(assigned), findsNothing);
    expect(find.text('ضهر'), findsOneWidget);
  });

  testWidgets('a coach with no workouts is told to make one first', (tester) async {
    await _open(tester, []);

    expect(find.text('لا توجد تمارين. أنشئ تمريناً أولاً.'), findsOneWidget);
  });
}
