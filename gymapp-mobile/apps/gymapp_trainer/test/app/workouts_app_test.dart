import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/program_builder_screen.dart';
import 'package:gymapp_trainer/features/workouts/presentation/screens/template_library_screen.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// The Workouts tab in the whole coach app: the lists, building a workout, a template or a program,
/// and the coach's own exercises.
late TestApiClient t;

/// What the server keeps; a test adds to it or breaks it.
late List<Map<String, dynamic>> workouts;
late bool broken;

/// A workout in a list, with what [differs] about it.
Map<String, dynamic> _workout(Map<String, dynamic> differs) => {...Samples.workoutInList(), 'nameAr': null, ...differs};

Future<CoachApp> _open(WidgetTester tester, {String at = AppRoutes.workouts}) async {
  final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.trainingWorkouts, FeatureFlagKeys.trainingPrograms});
  await tapAndSettle(tester, find.widgetWithText(NavigationDestination, 'Workouts'));
  if (at != AppRoutes.workouts) await app.go(at);
  return app;
}

/// Presses [button] twice before the screen can be drawn again.
Future<void> _pressTwice(WidgetTester tester, Finder button) async {
  final press = tester.widget<AppButton>(button).onPressed!;
  press();
  press();
  await tester.pumpAndSettle();
}

Future<void> _addExercise(WidgetTester tester, String name) async {
  await tapAndSettle(tester, find.text('Add Exercise'));
  await tapAndSettle(tester, find.widgetWithText(ListTile, name));
}

/// The minus and plus of the counter called [label] of the first exercise.
Finder _counter(String label, IconData icon) => find.descendant(
    of: find.ancestor(of: find.text(label).first, matching: find.byType(Column)).first, matching: find.byIcon(icon));

void main() {
  setUp(() async {
    t = buildTestApiClient();
    broken = false;
    workouts = [
      _workout({'id': 'w-1', 'name': 'Push Day', 'nameAr': 'يوم الدفع'}),
      _workout({'id': 'w-2', 'name': 'Leg Day'}),
      _workout({'id': 'tpl-1', 'name': 'Gym template', 'isTemplate': true}),
    ];
    dynamic answer(Object? body) => broken ? t.adapter.error(500) : t.adapter.ok(body);
    t.adapter
      ..onGet(ApiEndpoints.workouts, respond: (_) => answer(workouts))
      ..onGet(ApiEndpoints.workoutTemplates,
          respond: (_) => answer([for (final w in workouts) if (w['isTemplate'] == true) w]))
      ..onGet(ApiEndpoints.programs,
          respond: (_) => answer([
                {...Samples.program()..remove('weeks'), 'nameAr': 'برنامج القوة'},
              ]))
      ..onGet(ApiEndpoints.customExercises, respond: (_) => answer(<Object>[]))
      ..onGet(ApiEndpoints.exercises,
          respond: (_) => answer({
                'items': [
                  Samples.exercise(),
                  {...Samples.exercise(id: 'ex-2'), 'name': 'Plank', 'nameAr': 'بلانك'},
                ],
                'totalPages': 1,
              }));
    await openPhoneStores();
  });
  group('the lists', _listTests);
  group('building', _buildTests);
  group('the exercises of a new workout', _buildExercisesTests);
  group('changing a saved workout', _editTests);
  group('a program', _programTests);
  group('own exercises', _exerciseTests);
}

void _listTests() {
  testWidgets('a search finds a workout by either name, and says so when there is none', (tester) async {
    await _open(tester);
    final search = find.byType(TextField);

    await tester.enterText(search, 'push');
    await tester.pumpAndSettle();
    expect(find.text('Push Day'), findsOneWidget, reason: 'it has an Arabic name too');
    expect(find.text('Leg Day'), findsNothing);

    await tester.enterText(search, 'swimming');
    await tester.pumpAndSettle();
    expect(find.text('No results'), findsOneWidget);
    expect(find.text('Create your first workout'), findsNothing);

    await tapAndSettle(tester, find.byIcon(Icons.clear));
    expect(find.text('Leg Day'), findsOneWidget);
  });

  testWidgets('every list can be tried again when it did not load', (tester) async {
    broken = true;
    await _open(tester);
    for (final (tab, found) in [('My Workouts', 'Push Day'), ('Templates', 'Gym template'), ('Programs', '8-Week Strength')]) {
      broken = true;
      await tapAndSettle(tester, find.text(tab));
      expect(find.text(found), findsNothing, reason: tab);
      broken = false;
      await tapAndSettle(tester, find.text('Retry'));
      expect(find.text(found), findsOneWidget, reason: '$tab, in English on an English phone');
    }
  });

  testWidgets('each line and menu item opens what it names', (tester) async {
    t.adapter
      ..onGet(ApiEndpoints.workoutById(const WorkoutId('w-2')), respond: (_) => t.adapter.ok(Samples.workout()))
      ..onGet(ApiEndpoints.programById(const ProgramId('prog-1')), respond: (_) => t.adapter.ok(Samples.program()));
    final app = await _open(tester);

    await tapAndSettle(tester, find.text('Leg Day'));
    expect(app.at, '/workouts/builder/w-2');
    await app.back();
    for (final (item, address) in [('Exercise Manager', '/workouts/exercises'), ('Program Builder', '/workouts/program-builder')]) {
      await tapAndSettle(tester, find.byType(PopupMenuButton<String>));
      await tapAndSettle(tester, find.text(item));
      expect(app.at, address);
      await app.back();
    }
    await tapAndSettle(tester, find.text('Programs'));
    await tapAndSettle(tester, find.text('8-Week Strength'));
    expect(app.at, '/workouts/program-builder/prog-1');
  });
}

/// The server keeps the new workout, as the coach sent it.
void _serverKeepsNewOnes() => t.adapter.onPost(ApiEndpoints.workouts, respond: (r) {
      final sent = r.bodyAsMap!;
      workouts.add(_workout({'id': 'new', 'name': sent['name'], 'nameAr': sent['nameAr'], 'isTemplate': sent['isTemplate']}));
      return t.adapter.created('new');
    });

void _buildTests() {
  testWidgets('a new workout is saved once, however fast the coach taps, and is in the list', (tester) async {
    _serverKeepsNewOnes();
    final app = await _open(tester);
    await tapAndSettle(tester, find.text('New Workout'));
    await fillFields(tester, {'Workout Name (English)': 'Pull Day'});
    await _addExercise(tester, 'Plank');

    await _pressTwice(tester, find.widgetWithText(AppButton, 'Save Workout'));

    expect(app.sent('POST', ApiEndpoints.workouts), hasLength(1));
    expect(app.at, AppRoutes.workouts);
    expect(find.text('Pull Day'), findsOneWidget);
  });

  testWidgets('one named only in Arabic is saved', (tester) async {
    _serverKeepsNewOnes();
    final app = await _open(tester, at: AppRoutes.workoutBuilder);
    await fillFields(tester, {'Workout Name (Arabic)': 'يوم السحب', 'Description': ' ظهر '});
    await _addExercise(tester, 'Plank');

    await tapAndSettle(tester, find.text('Save Workout'));

    final sent = app.sent('POST', ApiEndpoints.workouts).single!;
    expect((sent['name'], sent['nameAr'], sent['description']), ('يوم السحب', 'يوم السحب', 'ظهر'));
  });

  testWidgets('«New Template» makes a template', (tester) async {
    _serverKeepsNewOnes();
    await _open(tester);
    await tapAndSettle(tester, find.text('Templates'));
    await tapAndSettle(tester, find.text('New Template'));
    await fillFields(tester, {'Workout Name (English)': 'Full Body'});
    await _addExercise(tester, 'Plank');

    await tapAndSettle(tester, find.text('Save Workout'));

    expect(find.byType(TemplateLibraryScreen), findsOneWidget);
    expect(find.text('Full Body'), findsOneWidget, reason: 'in the Templates tab the coach is back on');
  });
}

void _buildExercisesTests() {
  testWidgets('exercises can be found, counted, moved and taken out before saving', (tester) async {
    _serverKeepsNewOnes();
    final app = await _open(tester, at: AppRoutes.workoutBuilder);
    await fillFields(tester, {'Workout Name (English)': 'Mix'});
    await tapAndSettle(tester, find.text('Add Exercise'));
    await tester.enterText(find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)), 'plan');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Bench Press'), findsNothing);
    await tapAndSettle(tester, find.widgetWithText(ListTile, 'Plank'));
    await _addExercise(tester, 'Bench Press');
    await _addExercise(tester, 'Bench Press');

    await tapAndSettle(tester, _counter('Sets', Icons.add).first);
    await tapAndSettle(tester, _counter('Reps', Icons.remove).first);
    await tapAndSettle(tester, _counter('Rest (s)', Icons.add).first);
    tester.widget<ReorderableListView>(find.byType(ReorderableListView)).onReorder!(0, 2);
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byIcon(Icons.delete_outline).last);
    await tapAndSettle(tester, find.text('Save Workout'));

    expect(app.sent('POST', ApiEndpoints.workouts).single!['exercises'], [
      {'exerciseId': 'ex-1', 'sets': 3, 'reps': '12', 'restSeconds': 60},
      {'exerciseId': 'ex-2', 'sets': 4, 'reps': '11', 'restSeconds': 75},
    ]);
  });

  testWidgets('one the server refused stays on the screen with the reason', (tester) async {
    t.adapter.onPost(ApiEndpoints.workouts, respond: (_) => t.adapter.error(500));
    final app = await _open(tester, at: AppRoutes.workoutBuilder);
    await fillFields(tester, {'Workout Name (English)': 'Pull Day'});
    await _addExercise(tester, 'Plank');

    await tapAndSettle(tester, find.text('Save Workout'));

    expect(find.byType(SnackBar), findsOneWidget);
    expect(app.at, AppRoutes.workoutBuilder);
    expect(find.text('Pull Day'), findsOneWidget);
    expect(find.widgetWithText(AppButton, 'Save Workout'), findsOneWidget, reason: 'can be pressed again');
  });

  testWidgets('without exercises it says what is missing', (tester) async {
    final app = await _open(tester, at: AppRoutes.workoutBuilder);
    await fillFields(tester, {'Workout Name (English)': 'Empty'});
    await tapAndSettle(tester, find.text('Save Workout'));
    expect(find.text('Add at least one exercise before saving'), findsOneWidget);
    expect(app.sent('POST', ApiEndpoints.workouts), isEmpty);
  });

  testWidgets('exercises that cannot load or be found are not an empty list', (tester) async {
    broken = true;
    await _open(tester, at: AppRoutes.workoutBuilder);
    await tapAndSettle(tester, find.text('Add Exercise'));
    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    expect(find.widgetWithText(ListTile, 'Plank'), findsOneWidget);

    await tester.enterText(find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No results'), findsOneWidget);
  });
}

void _editTests() {
  final path = ApiEndpoints.workoutById(const WorkoutId('w-1'));

  testWidgets('the Arabic name can be taken off it', (tester) async {
    t.adapter
      ..onGet(path, respond: (_) => t.adapter.ok(Samples.workout()))
      ..onPut(path, respond: (_) => t.adapter.ok(null));
    final app = await _open(tester, at: '/workouts/builder/w-1');

    await fillFields(tester, {'Workout Name (Arabic)': ''});
    await tapAndSettle(tester, find.text('Save Workout'));

    // Empty, not left out: the server keeps the old one when it gets none.
    expect(app.sent('PUT', path).single, containsPair('nameAr', ''));
  });

  testWidgets('one that did not load cannot be saved over, and can be tried again', (tester) async {
    broken = true;
    t.adapter.onGet(path, respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok(Samples.workout()));
    await _open(tester, at: '/workouts/builder/w-1');
    expect(find.text('Save'), findsNothing);
    expect(find.text('Save Workout'), findsNothing);

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));

    expect(find.text('Push Day A'), findsOneWidget);
    expect(find.text('Bench Press'), findsOneWidget);
  });
}

void _programTests() {
  setUp(() => t.adapter.onPost(ApiEndpoints.programs, respond: (_) => t.adapter.created('prog-2')));

  Finder days() => find.byWidgetPredicate((w) => w is ListTile && w.dense == true);

  Future<void> pick(WidgetTester tester, int day, String workout) async {
    await tapAndSettle(tester, days().at(day));
    await tapAndSettle(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text(workout)));
  }

  testWidgets('is saved once with its weeks, each starting on Saturday', (tester) async {
    final app = await _open(tester, at: AppRoutes.programBuilder);
    for (var i = 0; i < 3; i++) {
      await tapAndSettle(tester, find.byIcon(Icons.remove_circle_outline));
    }
    await tapAndSettle(tester, find.byIcon(Icons.add_circle_outline));
    await fillFields(tester, {'Program Name (Arabic)': 'أول شهر'});
    await pick(tester, 0, 'Push Day');
    await pick(tester, 1, 'Leg Day');
    await pick(tester, 1, 'Rest day');

    await _pressTwice(tester, find.widgetWithText(AppButton, 'Save Program'));

    expect(app.sent('POST', ApiEndpoints.programs), [
      {
        'trainerId': kTrainerId,
        'gymId': kGymId,
        'name': 'أول شهر',
        'nameAr': 'أول شهر',
        'description': null,
        'durationWeeks': 2,
        'weeks': [
          {
            'weekNumber': 1,
            'dayWorkouts': [
              {'dayOfWeek': 'Saturday', 'workoutId': 'w-1'},
            ],
          },
          {'weekNumber': 2, 'dayWorkouts': <Object>[]},
        ],
        'isTemplate': false,
      },
    ]);
    expect(find.byType(ProgramBuilderScreen), findsNothing);
  });

  testWidgets('without a name is not sent, and one that is refused stays', (tester) async {
    t = buildTestApiClient();
    t.adapter
      ..onGet(ApiEndpoints.workouts, respond: (_) => t.adapter.ok(workouts))
      ..onPost(ApiEndpoints.programs, respond: (_) => t.adapter.error(500));
    final app = await _open(tester, at: AppRoutes.programBuilder);
    await tapAndSettle(tester, find.text('Save'));
    expect(app.sent('POST', ApiEndpoints.programs), isEmpty);
    expect(find.byType(SnackBar), findsOneWidget);

    await fillFields(tester, {'Program Name (English)': 'First month'});
    await tapAndSettle(tester, find.text('Save'));
    expect(app.at, AppRoutes.programBuilder);
    expect(find.text('First month'), findsOneWidget);
  });

  testWidgets('a day whose workout was deleted since is not shown as a rest day', (tester) async {
    final program = Samples.program();
    ((program['weeks'] as List).first as Map)['dayWorkouts'] = [
      {'dayOfWeek': 'Saturday', 'workoutId': 'deleted'},
    ];
    t.adapter.onGet(ApiEndpoints.programById(const ProgramId('prog-1')), respond: (_) => t.adapter.ok(program));
    await _open(tester, at: '/workouts/program-builder/prog-1');

    expect(find.descendant(of: days().first, matching: find.text('Workout')), findsOneWidget);
    expect(find.text('Rest day'), findsNWidgets(13));
    expect(find.text('Save Program'), findsNothing, reason: 'a saved program is only looked at');
  });
}

void _exerciseTests() {
  Future<CoachApp> openForm(WidgetTester tester) async {
    final app = await _open(tester, at: AppRoutes.exerciseManager);
    await tapAndSettle(tester, find.byType(FloatingActionButton));
    return app;
  }

  Future<void> choose(WidgetTester tester, String now, String then) async {
    await tapAndSettle(tester, find.text(now).last);
    await tapAndSettle(tester, find.text(then).last);
  }

  testWidgets('one named only in Arabic is added once, with its equipment and kind', (tester) async {
    t.adapter.onPost(ApiEndpoints.exercises, respond: (_) => t.adapter.created('mine'));
    final app = await openForm(tester);
    await fillFields(tester, {'Name (Arabic)': 'زحلقة'});
    await tapAndSettle(tester, find.widgetWithText(FilterChip, 'Legs'));
    await tapAndSettle(tester, find.widgetWithText(FilterChip, 'Core'));
    await tapAndSettle(tester, find.widgetWithText(FilterChip, 'Legs'));
    await choose(tester, 'No equipment', 'Barbell');
    await choose(tester, 'Strength', 'Flexibility');

    await _pressTwice(tester, find.widgetWithText(AppButton, 'Add'));

    expect(app.sent('POST', ApiEndpoints.exercises), [
      {
        'name': 'زحلقة',
        'nameAr': 'زحلقة',
        'muscleGroups': ['Core'],
        'equipment': 'Barbell',
        'category': 'Flexibility',
        'scope': 'GymSpecific',
        'gymId': kGymId,
        'createdBy': kTrainerId,
      },
    ]);
    expect(find.text('Exercise added'), findsOneWidget);
  });

  testWidgets('one with no name at all is not sent', (tester) async {
    final app = await openForm(tester);
    await tapAndSettle(tester, find.widgetWithText(FilterChip, 'Legs'));
    await tapAndSettle(tester, find.text('Add'));
    expect(find.text('Enter a name'), findsOneWidget);
    expect(app.sent('POST', ApiEndpoints.exercises), isEmpty);
  });

  testWidgets('one that was not added says why in the form', (tester) async {
    t.adapter.onPost(ApiEndpoints.exercises, respond: (_) => t.adapter.error(500));
    await openForm(tester);
    await fillFields(tester, {'Name (English)': 'Sled'});
    await tapAndSettle(tester, find.widgetWithText(FilterChip, 'Legs'));
    await tapAndSettle(tester, find.text('Add'));

    expect(find.textContaining('Failed to save: '), findsOneWidget);
    expect(find.text('New Custom Exercise'), findsOneWidget);
    await tapAndSettle(tester, find.text('Cancel'));
    expect(find.text('New Custom Exercise'), findsNothing);
  });

  testWidgets('the library is searched in either language, and "none of your own" is not said of a search', (tester) async {
    broken = true;
    await _open(tester, at: AppRoutes.exerciseManager);
    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    await tester.enterText(find.byType(TextField), 'بلانك');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Plank'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Bench Press'), findsNothing);

    await tapAndSettle(tester, find.text('My Custom'));
    expect(find.text('No results'), findsOneWidget);
    await tapAndSettle(tester, find.byIcon(Icons.clear));
    expect(find.text('No custom exercises'), findsOneWidget);
  });
}
