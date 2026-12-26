import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_builder_screen.dart';
import 'package:gymapp_trainer/features/plans/data/plan_draft.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_builder_screen.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/exercise_matcher.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_exercises.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/exercise_progress_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_template_picker.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/report_exercises/report_exercises_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/report_exercises/report_exercises_screen.dart';

import '../exercise_progress_fixtures.dart';
import '../integration/helpers/test_api_client.dart';

/// The save bar pinned to the bottom of these four pages stretched across the whole iPad while
/// the page above it stayed a readable column. It is now as wide as the page; phones are as before.
typedef _Device = ({String name, Size size, double pageWidth});

const _devices = <_Device>[
  (name: 'iPad portrait', size: Size(820, 1180), pageWidth: 720),
  (name: 'iPad landscape', size: Size(1180, 820), pageWidth: 960),
  (name: 'phone', size: Size(390, 844), pageWidth: 390),
];

/// A page and how to bring its bottom bar on screen; returns the bar's main button.
typedef _Page = ({Widget Function() screen, List<Override> Function() overrides, Future<Finder> Function(WidgetTester) button});

Future<void> _pump(WidgetTester tester, _Device device, _Page page) async {
  tester.view.physicalSize = device.size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: page.overrides(),
    child: MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: page.screen(),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<Finder> _only(WidgetTester tester) async => find.byType(FilledButton).last;

final _sessionExercises = (
  screen: () => const SessionExercisesScreen(sessionId: 's9', clientId: 'c1'),
  overrides: () => [
        sessionLibraryAvailableProvider.overrideWith((ref) => false),
        clientExerciseProgressProvider('c1').overrideWith((ref) async => trialBoard()),
      ],
  button: _only,
);

final _planBuilder = (
  screen: () => PlanBuilderScreen(args: PlanBuilderArgs(mode: PlanBuilderMode.assign, draft: PlanDraft.blank(), clientId: 'c1')),
  overrides: () => <Override>[],
  button: _only,
);

final _reportReview = (
  screen: () => const ReportExercisesScreen(sessionId: 's1'),
  overrides: () => [
        reportReviewProvider('s1').overrideWith((ref) async => ReportReview(
              clientId: 'c1',
              read: ReportExercises.read('بنش بريس 3 في 10', ExerciseMatcher(const [])),
              saved: const [],
              library: const [],
            )),
        isFeatureEnabledProvider.overrideWith((ref, flag) => true),
      ],
  button: (WidgetTester tester) async => find.byKey(const Key('review_confirm')),
);

/// The diet page shows its bar once a target is worked out and a diet is picked.
List<Override> _dietServer() {
  final t = buildTestApiClient();
  const diet = {'key': 'fat_loss', 'name': 'تخسيس', 'nameAr': 'تخسيس', 'goal': 'FatLoss', 'mealsPerDay': 5};
  t.adapter
    ..onPost(ApiEndpoints.calorieTarget,
        respond: (_) => t.adapter.ok({
              'bmr': 1450, 'maintenance': 2000, 'calories': 1600, 'proteinGrams': 140, 'carbsGrams': 155, 'fatGrams': 45, 'goal': 'FatLoss',
            }))
    ..onGet(ApiEndpoints.readyDiets, respond: (_) => t.adapter.ok([diet]))
    ..onGet(ApiEndpoints.readyDietByKey('fat_loss'),
        respond: (_) => t.adapter.ok({'summary': diet, 'calories': 1600, 'days': <Object>[]}));
  return [apiClientProvider.overrideWithValue(t.apiClient)];
}

final _dietBuilder = (
  screen: () => const DietBuilderScreen(
        clientId: 'client-1',
        prefill: DietPrefill(sex: DietSex.female, age: 28, weightKg: 72, goal: DietGoal.fatLoss),
      ),
  overrides: _dietServer,
  button: (WidgetTester tester) async {
    await tester.enterText(find.byKey(const Key('diet-height')), '165');
    for (final step in const [Key('diet-calculate'), Key('diet-fat_loss')]) {
      await tester.scrollUntilVisible(find.byKey(step), 150, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(step));
      await tester.pumpAndSettle();
    }
    return find.byKey(const Key('diet-give'));
  },
);

void main() {
  final pages = <String, _Page>{
    'session exercises': _sessionExercises,
    'plan builder': _planBuilder,
    'report review': _reportReview,
    'diet builder': _dietBuilder,
  };

  for (final MapEntry(key: name, value: page) in pages.entries) {
    for (final device in _devices) {
      testWidgets('$name: the bottom bar is as wide as the page on ${device.name}', (tester) async {
        await _pump(tester, device, page);
        final button = await page.button(tester);

        expect(tester.takeException(), isNull);
        expect(tester.getSize(button).width, device.pageWidth - 32, reason: '16 px of padding on each side');
        expect(tester.getCenter(button).dx, device.size.width / 2, reason: 'centred under the page');
      });
    }
  }
}
