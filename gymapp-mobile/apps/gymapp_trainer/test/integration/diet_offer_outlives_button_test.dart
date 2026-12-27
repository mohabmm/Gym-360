import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/core/router.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/plans/presentation/client_plan_tab.dart';
import 'package:gymapp_trainer/features/plans/presentation/client_plans_screen.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_builder_screen.dart';

import 'helpers/test_api_client.dart';

/// Reported by a coach, 27 Dec 2026: "Give a diet plan" did nothing. The client had just been given
/// a training plan, so the list behind the question reloaded and took away the "Write a plan"
/// button that asked it; the answer was then thrown away with the button.
late TestApiClient t;

const _program = {
  'key': 'full_body',
  'name': 'Full body',
  'nameAr': 'فول بادي',
  'description': 'Three days',
  'descriptionAr': 'تلات أيام',
  'category': 'Classic',
  'level': 'Beginner',
  'goal': 'GeneralFitness',
  'durationWeeks': 1,
  'daysPerWeek': 1,
};

const _document = {
  'schemaVersion': 1,
  'weeks': [
    {
      'week': 1,
      'days': [
        {
          'key': 'w1-A',
          'title': 'Day A',
          'exercises': [
            {'key': 'e1', 'name': 'Squat', 'sets': 3, 'reps': '10', 'restSeconds': 60},
          ],
        },
      ],
    },
  ],
};

const _summary = {
  'id': 'plan-1',
  'traineeId': kClientId,
  'trainerId': 'coach-1',
  'name': 'Full body',
  'goal': 'GeneralFitness',
  'durationWeeks': 1,
  'daysPerWeek': 1,
  'workoutCount': 1,
  'startDate': '2026-12-27',
  'status': 'Active',
  'version': 1,
  'updatedAt': '2026-12-27T08:00:00Z',
};

Map<String, dynamic> _overviewRow({required bool hasPlan}) => {
      'traineeId': kClientId,
      if (hasPlan) ...{'planId': 'plan-1', 'planName': 'Full body', 'thisWeek': 0, 'weekTarget': 1, 'doneCount': 0, 'total': 1},
    };

/// The server of a client with no training plan until one is given.
void _serve() {
  var given = false;
  t = buildTestApiClient();
  t.adapter
    ..onGet(ApiEndpoints.traineePlanAccess(kClientId), respond: (_) => t.adapter.ok({'limit': 'None', 'maxDays': 0, 'limitedPlan': null}))
    ..onGet(ApiEndpoints.planTemplates, respond: (_) => t.adapter.ok(const []))
    ..onGet(ApiEndpoints.planPrograms, respond: (_) => t.adapter.ok(const [_program]))
    ..onGet(ApiEndpoints.planProgramByKey('full_body'), respond: (_) => t.adapter.ok(const {'summary': _program, 'document': _document}))
    ..onGet(ApiEndpoints.coachPlanOverview,
        respond: (_) => t.adapter.ok({'inactiveDays': 5, 'clients': [_overviewRow(hasPlan: given)]}))
    ..onGet(ApiEndpoints.traineePlans(kClientId),
        respond: (_) => t.adapter.ok({
              'active': given ? {'summary': _summary, 'document': _document} : null,
              'history': const [],
            }))
    ..onGet(ApiEndpoints.clientDiet(kClientId), respond: (_) => t.adapter.ok({'plan': null, 'lastWeek': const []}))
    ..onPost(ApiEndpoints.trainingPlans, respond: (_) {
      given = true;
      return t.adapter.ok(const {'summary': _summary, 'document': _document});
    });
}

Future<void> _pump(WidgetTester tester, Widget page) async {
  _serve();
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      isFeatureEnabledProvider.overrideWith((ref, key) => key == FeatureFlagKeys.nutrition),
      clientRosterProvider.overrideWith((ref) async => const [
            ClientSummary(user: UserModel(id: kClientId, email: 'c@t', firstName: 'Osama', lastName: 'Rashad', role: 'Trainee')),
          ]),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => page),
        GoRoute(path: AppRoutes.planBuilder, builder: (_, state) => PlanBuilderScreen(args: state.extra! as PlanBuilderArgs)),
      ]),
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
}

/// Gives the client a training plan, up to the question about the diet.
Future<void> _givePlanFrom(WidgetTester tester, Finder button) async {
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Full body').first);
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining('Give plan ·'));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('diet-onboarding-offer')), findsOneWidget);
}

final _writePlan = find.byKey(const ValueKey('write-plan-$kClientId'));

void main() {
  final entries = {
    "My clients' plans": (page: const ClientPlansScreen() as Widget, button: _writePlan),
    "the client's own page": (
      page: const Scaffold(body: ClientPlanTab(clientId: kClientId, isArabic: false)),
      button: find.text('Give a plan'),
    ),
  };

  for (final MapEntry(key: name, value: entry) in entries.entries) {
    testWidgets('from $name, "Give a diet plan" opens the diet though its button is gone', (tester) async {
      await _pump(tester, entry.page);
      await _givePlanFrom(tester, entry.button);
      expect(entry.button, findsNothing, reason: 'the client has a plan now, so the list behind has no such button');

      await tester.tap(find.text('Give a diet plan'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('diet-start-written')), findsOneWidget);
      expect(find.byKey(const Key('diet-start-ready')), findsOneWidget);
    });

    testWidgets('from $name, "Later" only closes the question', (tester) async {
      await _pump(tester, entry.page);
      await _givePlanFrom(tester, entry.button);

      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('diet-onboarding-offer')), findsNothing);
      expect(find.byKey(const Key('diet-start-written')), findsNothing);
    });
  }

  testWidgets('both ways to a diet open after the list reloaded: written, and a ready one', (tester) async {
    await _pump(tester, const ClientPlansScreen());
    await _givePlanFrom(tester, _writePlan);
    await tester.tap(find.text('Give a diet plan'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('diet-start-ready')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('diet-calculate')), findsOneWidget);
  });
}
