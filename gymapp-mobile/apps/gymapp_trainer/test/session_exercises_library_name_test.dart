import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/plans/data/session_plan_days.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/library_names.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_draft.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_template_picker.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_exercises.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/exercise_matcher.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/report_exercises/report_exercises_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/report_exercises/report_review_form.dart';

import 'exercise_progress_fixtures.dart';
import 'features/sessions/exercise_library_fixture.dart';
import 'integration/helpers/test_api_client.dart';

/// «سحب عالي» written by hand and «السحب العالي» of the library were two exercises in the client's
/// progress, and twice in one session after the voice report.
void main() {
  group('names', _nameTests);
  testWidgets('the library is offered under a name typed by hand; a tap makes it that exercise', _typedNameTest);
  test('an exercise of the report that is saved under a name typed by hand is said to be there', _reportTest);
}

void _nameTests() {
  final names = LibraryNames(seededLibrary);

  test('the same exercise has one key however it is written', () {
    expect(names.keyOf('سحب عالي'), names.keyOf('Lat Pulldown'));
    expect(names.keyOf('بنش'), names.keyOf('ضغط الصدر بالبار'));
    expect(names.keyOf('سحب أرضي'), isNot(names.keyOf('سحب عالي')));
    expect(names.keyOf('تمرين اخترعته'), names.keyOf(' تمرين  اخترعته '));
  });

  test('what may be meant comes likeliest first, and nothing for words that name no exercise', () {
    expect(names.suggest('سحب عالي').first.name, 'Lat Pulldown');
    expect(names.suggest('بنش').first.name, 'Barbell Bench Press');
    expect(names.suggest('سح'), isEmpty);
    expect(names.suggest('كلمة غريبة'), isEmpty);
  });
}

Future<void> _typedNameTest(WidgetTester tester) async {
  final t = buildTestApiClient();
  final logs = ApiEndpoints.sessionExerciseLogs(const SessionId('s9'));
  t.adapter
    ..onGet(ApiEndpoints.clientExerciseProgress(kClient), respond: (_) => t.adapter.ok(trialBoardJson()))
    ..onPost(logs, respond: (_) => t.adapter.ok(null));
  tester.view.physicalSize = const Size(1080, 3000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      sessionLibraryAvailableProvider.overrideWith((ref) => false),
      sessionPlanDaysProvider(kClientId).overrideWith((ref) async => null),
      isFeatureEnabledProvider.overrideWith((ref, flag) => false),
      gymExerciseLibraryProvider.overrideWith((ref) async => seededLibrary),
    ],
    child: const MaterialApp(
      home: SessionExercisesScreen(sessionId: 's9', clientId: kClientId),
      locale: Locale('ar'),
      supportedLocales: [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();

  await tester.enterText(find.widgetWithText(TextFormField, 'التمرين'), 'سحب عالي');
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ActionChip, 'السحب العالي'));
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('library-suggestions')), findsNothing);

  for (final set in [1, 2, 3]) {
    await tester.enterText(find.widgetWithText(TextFormField, 'عدات م$set'), '10');
  }
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'حفظ التمارين'));
  await tester.pumpAndSettle();

  final item = (t.sent('POST', logs).single.bodyAsMap!['items'] as List).single as Map;
  expect((item['exerciseName'], item['exerciseNameAr']), ('Lat Pulldown', 'السحب العالي'));
}

void _reportTest() {
  final form = ReportReviewForm(ReportReview(
    clientId: kClientId,
    read: ReportExercises.read('سحب عالي 3 في 10 على 45', ExerciseMatcher(seededLibrary)),
    saved: [ExerciseRowDraft.fromReps(name: 'سحب عالي', reps: '10', weight: 40)],
    library: seededLibrary,
  ));

  expect(form.isRepeated(form.fromReport.single), isTrue);
  form.keepSaved = false;
  expect(form.isRepeated(form.fromReport.single), isFalse);
}
