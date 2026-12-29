import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/plans/data/plan_api.dart';
import 'package:gymapp_trainer/features/plans/data/session_plan_days.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/exercise_progress_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/exercise_source.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_template_picker.dart';

import 'exercise_progress_fixtures.dart';

/// A ready program (Upper / Lower) and the coach's own template (Full body).
const _program = PlanProgramSummaryModel(key: 'ul_4d', name: 'Upper / lower', nameAr: 'علوي / سفلي');
const _upper = PlanDayModel(key: 'u', title: 'Upper', titleAr: 'علوي', exercises: [
  PlanExerciseModel(key: 'e1', name: 'Bench press', sets: 3, reps: '8', targetWeightKg: 50),
]);
const _lower = PlanDayModel(key: 'l', title: 'Lower', exercises: [
  PlanExerciseModel(key: 'e2', name: 'Squat', sets: 4, reps: '6', targetWeightKg: 80),
]);
const _mine = PlanTemplateSummaryModel(id: 't1', isGymTemplate: false, name: 'Full body');
const _fullBody = PlanDayModel(key: 'f', title: 'Full body', exercises: [
  PlanExerciseModel(key: 'e3', name: 'Deadlift', sets: 3, reps: '5'),
]);

Future<void> _pump(WidgetTester tester, {bool library = true, SessionPlanDays? plan, String locale = 'en'}) async {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sessionLibraryAvailableProvider.overrideWith((ref) => library),
      clientExerciseProgressProvider('c1').overrideWith((ref) async => trialBoard()),
      sessionPlanDaysProvider('c1').overrideWith((ref) async => plan),
      planProgramsProvider.overrideWith((ref) async => const [_program]),
      planTemplatesProvider.overrideWith((ref) async => const [_mine]),
      planProgramProvider('ul_4d').overrideWith((ref) async => const PlanProgramModel(
            summary: _program,
            document: PlanDocumentModel(weeks: [
              PlanWeekModel(week: 1, days: [_upper, _lower]),
            ]),
          )),
      planTemplateProvider('t1').overrideWith((ref) async => const PlanTemplateModel(
            summary: _mine,
            document: PlanDocumentModel(weeks: [
              PlanWeekModel(week: 1, days: [_fullBody]),
            ]),
          )),
    ],
    child: MaterialApp(
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const SessionExercisesScreen(sessionId: 's9', clientId: 'c1'),
    ),
  ));
  await tester.pumpAndSettle();
}

Finder _name(String name) => find.widgetWithText(TextFormField, name);

ExerciseSource _selected(WidgetTester tester) =>
    tester.widget<SegmentedButton<ExerciseSource>>(find.byKey(const ValueKey('exercise-source'))).selected.single;

Future<void> _openTemplates(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('source-template')));
  await tester.pumpAndSettle();
}

void main() {
  group('picking', _pickingTests);
  group('switching', _switchingTests);
  group('a second template', _secondTemplateTests);
}

void _pickingTests() {
  testWidgets('no member plan: Template and From scratch, opening on scratch', (tester) async {
    await _pump(tester);

    expect(find.byKey(const ValueKey('source-template')), findsOneWidget);
    expect(find.byKey(const ValueKey('source-plan')), findsNothing);
    expect(_selected(tester), ExerciseSource.scratch);
  });

  testWidgets('a ready program fills its first day; another day is one tap away', (tester) async {
    await _pump(tester);
    await _openTemplates(tester);
    await tester.tap(find.text('Upper / lower'));
    await tester.pumpAndSettle();

    expect(_selected(tester), ExerciseSource.template);
    expect(find.text('Upper / lower'), findsOneWidget, reason: "the picked program's name heads the days");
    expect(_name('Bench press'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('plan-exercises-day-l')));
    await tester.pumpAndSettle();
    expect(_name('Squat'), findsOneWidget);
    expect(_name('Bench press'), findsNothing);
  });

  testWidgets("the coach's own template works the same, and the exercises stay editable", (tester) async {
    await _pump(tester);
    await _openTemplates(tester);
    await tester.tap(find.text('Full body').first);
    await tester.pumpAndSettle();

    expect(_name('Deadlift'), findsOneWidget);
    await tester.enterText(_name('Deadlift'), 'Romanian deadlift');
    await tester.pumpAndSettle();
    expect(_name('Romanian deadlift'), findsOneWidget);
  });

  testWidgets('plans off: no source switch at all', (tester) async {
    await _pump(tester, library: false);

    expect(find.byKey(const ValueKey('exercise-source')), findsNothing);
  });

  testWidgets('Arabic labels', (tester) async {
    await _pump(tester, locale: 'ar');

    expect(find.text('من قالب'), findsOneWidget);
    expect(find.text('من البداية'), findsOneWidget);
  });
}

void _switchingTests() {
  testWidgets('From scratch empties the template, Undo brings it back', (tester) async {
    await _pump(tester);
    await _openTemplates(tester);
    await tester.tap(find.text('Upper / lower'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('source-scratch')));
    await tester.pumpAndSettle();
    expect(_name('Bench press'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('undo-exercises')));
    await tester.pumpAndSettle();
    expect(_selected(tester), ExerciseSource.template);
    expect(_name('Bench press'), findsOneWidget);
  });

  testWidgets('Change picks another template (untouched exercises are swapped without asking)', (tester) async {
    await _pump(tester);
    await _openTemplates(tester);
    await tester.tap(find.text('Upper / lower'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('change-template')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full body').first);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('replace-exercises')), findsNothing);
    expect(_name('Deadlift'), findsOneWidget);
    expect(_name('Bench press'), findsNothing);
  });

  testWidgets("exercises the coach typed are replaced by a template only after asking", (tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextFormField).first, 'My own lift');
    await tester.pumpAndSettle();
    await _openTemplates(tester);
    await tester.tap(find.text('Upper / lower'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('keep-mine')));
    await tester.pumpAndSettle();
    expect(_name('My own lift'), findsOneWidget);
  });

  testWidgets('backing out of the sheet changes nothing', (tester) async {
    await _pump(tester);
    await _openTemplates(tester);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(_selected(tester), ExerciseSource.scratch);
  });
}

void _secondTemplateTests() {
  testWidgets('Undo after changing the template goes back to the first template, not only its exercises', (tester) async {
    await _pump(tester);
    await _openTemplates(tester);
    await tester.tap(find.text('Upper / lower'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full body'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(_name('Bench press'), findsOneWidget);
    expect(find.text('Upper / lower'), findsOneWidget);
    expect(find.text('Full body'), findsNothing);
  });

  testWidgets('backing out of a second template keeps the first one and its days', (tester) async {
    await _pump(tester);
    await _openTemplates(tester);
    await tester.tap(find.text('Upper / lower'));
    await tester.pumpAndSettle();
    await tester.enterText(_name('Bench press'), 'Incline press');
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full body'));
    await tester.pumpAndSettle();
    expect(find.text('Replace exercises?'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(_name('Incline press'), findsOneWidget);
    expect(find.text('Upper / lower'), findsOneWidget);
    expect(find.text('Full body'), findsNothing);
  });
}
