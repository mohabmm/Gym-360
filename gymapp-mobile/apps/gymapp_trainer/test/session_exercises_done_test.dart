import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/plans/data/session_plan_days.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_template_picker.dart';

import 'exercise_progress_fixtures.dart';
import 'integration/helpers/test_api_client.dart';

/// The plan's day is what the session may be. What is saved is what the coach says was done, and
/// next to each exercise he reads what the client did last time and what he asked for next.
late TestApiClient t;

final _logs = ApiEndpoints.sessionExerciseLogs(const SessionId('s9'));

const _push = PlanDayModel(key: 'w1d1', title: 'Push', exercises: [
  PlanExerciseModel(key: 'e1', name: 'Bench press', sets: 3, reps: '8-10'),
  PlanExerciseModel(key: 'e2', name: 'Barbell row', sets: 2, reps: '10'),
  PlanExerciseModel(key: 'e3', name: 'Dips', sets: 1, reps: '12'),
]);

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 5000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      sessionLibraryAvailableProvider.overrideWith((ref) => false),
      isFeatureEnabledProvider.overrideWith((ref, flag) => false),
      sessionPlanDaysProvider(kClientId).overrideWith((ref) async => SessionPlanDays(
            planId: 'p1',
            slots: PlanSlot.of(const PlanDocumentModel(weeks: [
              PlanWeekModel(week: 1, days: [_push]),
            ])),
            suggestedKey: 'w1d1',
          )),
    ],
    child: const MaterialApp(
      home: SessionExercisesScreen(sessionId: 's9', clientId: kClientId),
      locale: Locale('ar'),
      supportedLocales: [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Finder get _ticks => find.byKey(const ValueKey('exercise-done'));

Finder _saveButton(String label) => find.widgetWithText(FilledButton, label);

List<String> _saved() => [
      for (final r in t.adapter.recorded.where((r) => r.method == 'POST'))
        for (final item in (r.bodyAsMap!['items'] as List).cast<Map>()) item['exerciseName'] as String,
    ];

void main() {
  setUp(() {
    t = buildTestApiClient();
    t.adapter
      ..onGet(ApiEndpoints.clientExerciseProgress(kClient), respond: (_) => t.adapter.ok(trialBoardJson()))
      ..onPost(_logs, respond: (_) => t.adapter.ok(null));
  });

  testWidgets('a day from the plan saves only the exercises the coach marked as done', (tester) async {
    await _open(tester);
    expect(tester.widget<FilledButton>(_saveButton('حفظ التمارين')).onPressed, isNull,
        reason: 'nothing was done yet: there is nothing to save');

    await _tap(tester, _ticks.at(0));
    await _tap(tester, _saveButton('حفظ 1 من 3 تمارين'));

    expect(_saved(), ['Bench press']);
  });

  testWidgets('writing on an exercise is saying it was done; one tap says all of them were', (tester) async {
    await _open(tester);

    await tester.enterText(find.widgetWithText(TextFormField, 'كجم م1').at(1), '55');
    await tester.pumpAndSettle();
    expect(tester.widgetList<CheckboxListTile>(_ticks).map((c) => c.value), [false, true, false]);

    await _tap(tester, find.byKey(const ValueKey('all-done')));
    expect(tester.widgetList<CheckboxListTile>(_ticks).map((c) => c.value), [true, true, true]);
    await _tap(tester, _saveButton('حفظ التمارين'));

    expect(_saved(), ['Bench press', 'Barbell row', 'Dips']);
  });

  testWidgets("each exercise of the plan shows last time's weights and what the coach asked for next", (tester) async {
    await _open(tester);

    final lines = tester.widgetList<Text>(find.byKey(const ValueKey('last-time'))).map((w) => w.data!).toList();
    expect(lines, hasLength(2), reason: 'Dips is new: nothing to show');
    expect(lines.first, allOf(contains('آخر مرة'), contains('62.5'), contains('الهدف'), contains('65')));
    expect(lines.last, allOf(contains('آخر مرة'), contains('50'), isNot(contains('الهدف'))));
    expect(find.text('65'), findsNWidgets(3), reason: "the plan names no weight: the sets start from the coach's target");
  });
}
