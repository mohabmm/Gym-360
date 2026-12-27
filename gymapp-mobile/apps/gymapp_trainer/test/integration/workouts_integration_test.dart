import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/exercise_manager_screen.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/program_builder_screen.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/template_library_screen.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/workout_builder_screen.dart';

import 'helpers/coach_page.dart';
import 'helpers/sample_payloads.dart';
import 'helpers/signed_in_coach.dart';
import 'helpers/test_api_client.dart';

/// Workouts, templates, programs and the exercise library, in a gym that has them switched on.
/// (These tests used to send the requests themselves, so the screens could break without a failure.)
late TestApiClient t;

const _workout = WorkoutId('workout-1');

Future<void> _open(WidgetTester tester, Widget page) async {
  final container = (await tester.runAsync(() => signedInCoach(t)))!;
  addTearDown(container.dispose);
  await openCoachPage(tester, container, page);
}

void main() {
  setUp(() {
    t = buildTestApiClient();
    t.adapter
      ..onGet(ApiEndpoints.workouts, respond: (_) => t.adapter.ok([
            Samples.workoutInList(),
            {...Samples.workoutInList(id: 'tpl-1'), 'name': 'Gym template', 'isTemplate': true},
          ]))
      ..onGet(ApiEndpoints.exercises, respond: (_) => t.adapter.ok({
            'items': [
              Samples.exercise(),
              {...Samples.exercise(id: 'ex-2'), 'name': 'Plank'},
            ],
            'totalPages': 1,
          }));
  });
  group('my workouts', _libraryTests);
  group('a new workout', _newWorkoutTests);
  group('a saved workout', _savedWorkoutTests);
  group('a program', _programTests);
  group('my own exercises', _customExerciseTests);
}

void _libraryTests() {
  testWidgets("lists this coach's workouts with how many exercises they have, and no templates", (tester) async {
    await _open(tester, const TemplateLibraryScreen());

    final asked = t.requestWhere(method: 'GET', path: '/api/v1/training/workouts');
    expect((asked.q('trainerId'), asked.q('gymId')), (kTrainerId, kGymId));
    expect(find.text('Push Day A'), findsOneWidget);
    expect(find.text('2 exercises'), findsOneWidget);
    expect(find.text('Gym template'), findsNothing);
  });

  testWidgets('templates and programs of the gym have a tab each', (tester) async {
    t.adapter
      ..onGet(ApiEndpoints.workoutTemplates, respond: (_) => t.adapter.ok([
            {...Samples.workoutInList(id: 'tpl-1'), 'name': 'Gym template', 'isTemplate': true},
          ]))
      ..onGet(ApiEndpoints.programs, respond: (_) => t.adapter.ok([
            {...Samples.program()..remove('weeks'), 'weekCount': 2},
          ]));
    await _open(tester, const TemplateLibraryScreen());

    await tapAndSettle(tester, find.text('Templates'));
    expect(find.text('Gym template'), findsOneWidget);

    await tapAndSettle(tester, find.text('Programs'));
    expect(find.text('8-Week Strength'), findsOneWidget);
    expect(find.text('2 weeks'), findsOneWidget);
    expect(t.requestWhere(path: '/api/v1/training/programs').q('trainerId'), kTrainerId);
  });
}

void _newWorkoutTests() {
  setUp(() => t.adapter.onPost(ApiEndpoints.workouts, respond: (_) => t.adapter.created('workout-9')));

  testWidgets('is saved with the exercises picked from the library, in order', (tester) async {
    await _open(tester, const WorkoutBuilderScreen());
    await fillFields(tester, {'Workout Name (English)': 'Push Day'});
    for (final exercise in ['Plank', 'Bench Press']) {
      await tapAndSettle(tester, find.text('Add Exercise'));
      await tapAndSettle(tester, find.text(exercise).last);
    }
    await tapAndSettle(tester, find.byIcon(Icons.add).at(1));

    await tapAndSettle(tester, find.text('Save Workout'));

    expect(t.sent('POST', '/api/v1/training/workouts').single.bodyAsMap, {
      'trainerId': kTrainerId,
      'gymId': kGymId,
      'name': 'Push Day',
      'description': null,
      'exercises': [
        {'exerciseId': 'ex-2', 'sets': 4, 'reps': '12', 'restSeconds': 60},
        {'exerciseId': 'ex-1', 'sets': 3, 'reps': '12', 'restSeconds': 60},
      ],
      'isTemplate': false,
    });
    expect(find.text('open'), findsOneWidget, reason: 'back on the list');
  });

  testWidgets('without a name or an exercise is not sent', (tester) async {
    await _open(tester, const WorkoutBuilderScreen());

    await tapAndSettle(tester, find.text('Save Workout'));
    expect(find.text('Enter a workout name'), findsOneWidget);
    await fillFields(tester, {'Workout Name (English)': 'Push Day'});
    await tapAndSettle(tester, find.text('Save Workout'));

    expect(t.sent('POST', ApiEndpoints.workouts), isEmpty);
  });
}

void _savedWorkoutTests() {
  setUp(() => t.adapter
    ..onGet(ApiEndpoints.workoutById(_workout), respond: (_) => t.adapter.ok(Samples.workout()))
    ..onPut(ApiEndpoints.workoutById(_workout), respond: (_) => t.adapter.ok(null)));

  Future<Map<String, dynamic>> save(WidgetTester tester) async {
    await tapAndSettle(tester, find.text('Save Workout'));
    return t.sent('PUT', '/api/v1/training/workouts/workout-1').single.bodyAsMap!;
  }

  testWidgets('that only gets a new name keeps its rep range, weights, times and supersets', (tester) async {
    await _open(tester, const WorkoutBuilderScreen(workoutId: 'workout-1'));
    expect(find.text('8-12'), findsOneWidget);

    await fillFields(tester, {'Workout Name (English)': 'Push Day B'});
    final sent = await save(tester);

    expect((sent['name'], sent['nameAr'], sent['description']), ('Push Day B', 'يوم الدفع أ', 'Chest + triceps'));
    expect(sent['exercises'], [
      {
        'exerciseId': 'ex-1',
        'sets': 4,
        'reps': '8-12',
        'weight': 60.0,
        'restSeconds': 90,
        'notes': 'Slow down',
        'supersetGroupId': 'super-1',
      },
      {'exerciseId': 'ex-2', 'sets': 3, 'reps': '1', 'durationSeconds': 45, 'restSeconds': 30},
    ]);
  });

  testWidgets('counts on from the lower end of its rep range when the coach changes the reps', (tester) async {
    await _open(tester, const WorkoutBuilderScreen(workoutId: 'workout-1'));

    await tapAndSettle(tester, find.byIcon(Icons.add).at(2));

    final bench = ((await save(tester))['exercises'] as List).first as Map;
    expect((bench['reps'], bench['weight']), ('9', 60.0));
  });

  testWidgets('loses its description when the coach empties it', (tester) async {
    await _open(tester, const WorkoutBuilderScreen(workoutId: 'workout-1'));

    await fillFields(tester, {'Description': ''});

    expect((await save(tester))['description'], '', reason: 'the server keeps the old one when it gets none');
  });

  testWidgets('does not offer "save as template": the server never changes that afterwards', (tester) async {
    await _open(tester, const WorkoutBuilderScreen(workoutId: 'workout-1'));

    expect(find.text('Save as template'), findsNothing);
  });
}

void _programTests() {
  testWidgets('is saved week by week, with the picked workout on its day', (tester) async {
    t.adapter.onPost(ApiEndpoints.programs, respond: (_) => t.adapter.created('prog-9'));
    await _open(tester, const ProgramBuilderScreen());
    await fillFields(tester, {'Program Name (English)': 'Strength'});
    for (var i = 0; i < 2; i++) {
      await tapAndSettle(tester, find.byIcon(Icons.remove_circle_outline));
    }

    await tapAndSettle(tester, find.text('Mon').last);
    await tapAndSettle(tester, find.text('Push Day A'));
    await tester.ensureVisible(find.text('Save Program'));
    await tapAndSettle(tester, find.text('Save Program'));

    final sent = t.sent('POST', '/api/v1/training/programs').single.bodyAsMap!;
    expect((sent['name'], sent['durationWeeks'], sent['gymId']), ('Strength', 2, kGymId));
    expect(sent['weeks'], [
      {'weekNumber': 1, 'dayWorkouts': <Object>[]},
      {
        'weekNumber': 2,
        'dayWorkouts': [
          {'dayOfWeek': 'Monday', 'workoutId': 'workout-1'},
        ],
      },
    ]);
  });

  testWidgets('that is saved opens to look at only, with its workout on its day', (tester) async {
    t.adapter.onGet(ApiEndpoints.programById(const ProgramId('prog-1')), respond: (_) => t.adapter.ok(Samples.program()));
    await _open(tester, const ProgramBuilderScreen(programId: 'prog-1'));

    expect(find.text('8-Week Strength'), findsOneWidget);
    final monday = find.ancestor(of: find.text('Push Day A'), matching: find.byType(ListTile));
    expect(find.descendant(of: monday, matching: find.text('Mon')), findsOneWidget);
    expect(find.text('Save Program'), findsNothing, reason: 'saving it would make a second one');
  });
}

void _customExerciseTests() {
  setUp(() => t.adapter.onGet(ApiEndpoints.customExercises, respond: (_) => t.adapter.ok([
        {...Samples.exercise(id: 'mine-1'), 'name': 'Landmine Row', 'nameAr': null, 'scope': 'GymSpecific', 'gymId': kGymId},
      ])));

  /// Opens the library in a gym whose plan has the coach's own exercises [included] or not.
  Future<void> openLibrary(WidgetTester tester, {required bool included}) async {
    t.adapter.onGet(ApiEndpoints.planFeatures, respond: (_) => t.adapter.ok(Samples.planFeatures(ownExercises: included)));
    await _open(tester, const ExerciseManagerScreen());
  }

  testWidgets('have their own tab', (tester) async {
    await openLibrary(tester, included: true);
    expect(find.text('Landmine Row'), findsNothing);

    await tapAndSettle(tester, find.text('My Custom'));

    expect(find.text('Landmine Row'), findsOneWidget);
  });

  testWidgets('a new one is saved for this gym with its muscles', (tester) async {
    t.adapter.onPost(ApiEndpoints.exercises, respond: (_) => t.adapter.created('mine-2'));
    await openLibrary(tester, included: true);
    await tapAndSettle(tester, find.byType(FloatingActionButton));

    await tapAndSettle(tester, find.text('Add'));
    expect(find.text('Select at least one muscle group'), findsOneWidget);
    await fillFields(tester, {'Name (English)': 'Sled Push'});
    await tapAndSettle(tester, find.widgetWithText(FilterChip, 'Legs'));
    await tapAndSettle(tester, find.text('Add'));

    expect(t.sent('POST', '/api/v1/training/exercises').single.bodyAsMap, {
      'name': 'Sled Push',
      'muscleGroups': ['Legs'],
      'equipment': 'None',
      'category': 'Strength',
      'scope': 'GymSpecific',
      'gymId': kGymId,
      'createdBy': kTrainerId,
    });
    expect(find.text('Exercise added'), findsOneWidget);
  });

  testWidgets("a gym whose plan has none is told so before the form is filled in", (tester) async {
    await openLibrary(tester, included: false);

    await tapAndSettle(tester, find.byType(FloatingActionButton));

    expect(find.text("Custom exercises aren't included in your gym's current plan. Ask the gym to upgrade."), findsOneWidget);
    expect(find.text('New Custom Exercise'), findsNothing);
  });
}
