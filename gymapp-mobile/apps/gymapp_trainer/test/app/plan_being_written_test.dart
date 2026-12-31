import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// A coach needs ten minutes for a plan. The app asks for the gym's features every five and each
/// time he comes back to it; the page under his hands must not move, and what he wrote is still
/// there if the phone closed the app.
late TestApiClient t;

/// The gym's features, as the server answers them now.
late Set<String> _features;

void _answers() => t.adapter
  ..onGet(ApiEndpoints.featureFlagsMe,
      respond: (_) => t.adapter.ok({
            'flags': {for (final key in _features) key: true},
            'preset': 'test',
          }))
  ..onGet(ApiEndpoints.traineePlans(kClientId), respond: (_) => t.adapter.ok({'active': null, 'history': <Object>[]}))
  ..onGet(ApiEndpoints.traineePlanAccess(kClientId),
      respond: (_) => t.adapter.ok({'limit': 'None', 'maxDays': 0, 'limitedPlan': null}))
  ..onGet(ApiEndpoints.planTemplates, respond: (_) => t.adapter.ok(<Object>[]))
  ..onGet(ApiEndpoints.planPrograms, respond: (_) => t.adapter.ok(<Object>[]))
  ..onGet(ApiEndpoints.planExercises, respond: (_) => t.adapter.ok({'items': <Object>[]}));

final _all = {...FeatureFlagKeys.ptModuleDefaults};

Future<void> _openBlankPlan(WidgetTester tester, CoachApp app) async {
  await app.go('/clients/client-1');
  await tester.ensureVisible(find.widgetWithText(Tab, 'Plan'));
  await tapAndSettle(tester, find.widgetWithText(Tab, 'Plan'));
  await tapAndSettle(tester, find.text('Give a plan'));
  await tapAndSettle(tester, find.text('Start blank'));
}

Future<void> _addExercise(WidgetTester tester, String name) async {
  await tapAndSettle(tester, find.text('Add exercise'));
  await tester.enterText(find.byType(TextField).last, name);
  await tester.pumpAndSettle();
  await tapAndSettle(tester, find.text('Use "$name" as a free-text exercise'));
  await tapAndSettle(tester, find.text('Done'));
}

/// The app was closed by the phone, and is opened again.
Future<CoachApp> _closeAndOpen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
  return openCoachApp(tester, t = t.startedAgain());
}

void main() {
  setUp(() async {
    t = buildTestApiClient();
    _features = _all;
    _answers();
    await openPhoneStores();
  });

  testWidgets('stays on the screen when the app reads the features again', (tester) async {
    final app = await openCoachApp(tester, t);
    await _openBlankPlan(tester, app);
    await tester.enterText(find.widgetWithText(TextFormField, 'Plan name'), 'First month');

    await app.readFeaturesAgain();
    expect(app.at, AppRoutes.planBuilder);
    expect(find.text('First month'), findsOneWidget);

    _features = {..._all, FeatureFlagKeys.nutrition};
    await app.readFeaturesAgain();
    expect(app.at, AppRoutes.planBuilder, reason: 'another feature was switched on, not this one off');
    expect(find.text('First month'), findsOneWidget);
  });

  testWidgets('closes when the gym really switches plans off', (tester) async {
    final app = await openCoachApp(tester, t);
    await _openBlankPlan(tester, app);

    _features = {..._all}..remove(FeatureFlagKeys.ptTrainingPlan);
    await app.readFeaturesAgain();

    expect(app.at, AppRoutes.home);
  });

  testWidgets('is offered again after the app was closed, and can be given then', (tester) async {
    t.adapter.onPost(ApiEndpoints.trainingPlans, respond: (_) => t.adapter.ok(Samples.trainingPlan()));
    await _openBlankPlan(tester, await openCoachApp(tester, t));
    await tester.enterText(find.widgetWithText(TextFormField, 'Plan name'), 'First month');
    await _addExercise(tester, 'Squat');

    final app = await _closeAndOpen(tester);
    await _openBlankPlan(tester, app);
    await tapAndSettle(tester, find.text('Carry on with it'));
    expect(find.text('First month'), findsOneWidget);
    expect(find.text('Squat'), findsOneWidget);

    await tapAndSettle(tester, find.textContaining('Give plan ·'));
    final content = app.sent('POST', ApiEndpoints.trainingPlans).single!['content'] as Map;
    expect(content['name'], 'First month');

    await _openBlankPlan(tester, app);
    expect(find.text('Carry on with it'), findsNothing, reason: 'it was given: nothing is unfinished');
  });

  testWidgets('is not offered once the coach threw it away', (tester) async {
    var app = await openCoachApp(tester, t);
    await _openBlankPlan(tester, app);
    await tester.enterText(find.widgetWithText(TextFormField, 'Plan name'), 'First month');
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Leave'));

    app = await _closeAndOpen(tester);
    await _openBlankPlan(tester, app);
    expect(find.text('Carry on with it'), findsNothing);
    expect(find.text('First month'), findsNothing);
  });
}
