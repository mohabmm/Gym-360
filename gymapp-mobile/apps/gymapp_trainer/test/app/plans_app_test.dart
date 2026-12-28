import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_builder_screen.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// The training plan a coach gives a client, what they are told when it is refused, long work that
/// is not lost by one press on back, and the coach's own money.
late TestApiClient t;

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores();
  });
  group('a plan for a client', _givePlanTests);
  group('work not saved yet', _unsavedTests);
  group('earnings', _earningsTests);
}

/// A plan from scratch with one exercise, ready to give to the client.
Future<CoachApp> _buildPlan(WidgetTester tester) async {
  t.adapter
    ..onGet(ApiEndpoints.traineePlans(kClientId), respond: (_) => t.adapter.ok({'active': null, 'history': <Object>[]}))
    ..onGet(ApiEndpoints.traineePlanAccess(kClientId),
        respond: (_) => t.adapter.ok({'limit': 'None', 'maxDays': 0, 'limitedPlan': null}))
    ..onGet(ApiEndpoints.planTemplates, respond: (_) => t.adapter.ok(<Object>[]))
    ..onGet(ApiEndpoints.planPrograms, respond: (_) => t.adapter.ok(<Object>[]))
    ..onGet(ApiEndpoints.planExercises, respond: (_) => t.adapter.ok({'items': <Object>[]}));
  final app = await openCoachApp(tester, t);
  await app.go('/clients/client-1');
  await tester.ensureVisible(find.widgetWithText(Tab, 'Plan'));
  await tapAndSettle(tester, find.widgetWithText(Tab, 'Plan'));
  await tapAndSettle(tester, find.text('Give a plan'));
  await tapAndSettle(tester, find.text('Start blank'));
  await tester.enterText(find.widgetWithText(TextFormField, 'Plan name'), 'First month');
  await tapAndSettle(tester, find.text('Add exercise'));
  await tester.enterText(find.byType(TextField).last, 'Squat');
  await tester.pumpAndSettle();
  await tapAndSettle(tester, find.text('Use "Squat" as a free-text exercise'));
  await tapAndSettle(tester, find.text('Done'));
  return app;
}

final _give = find.textContaining('Give plan ·');

void _givePlanTests() {
  testWidgets('is given once, however fast the coach taps, from the day they picked', (tester) async {
    t.adapter.onPost(ApiEndpoints.trainingPlans, respond: (_) => t.adapter.ok(Samples.trainingPlan()));
    final app = await _buildPlan(tester);
    final start = DateUtils.addDaysToDate(DateUtils.dateOnly(DateTime.now()), 3);
    await tapAndSettle(tester, find.byIcon(Icons.event));
    await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
    await tester.enterText(find.byType(TextField).last, '${start.month}/${start.day}/${start.year}');
    await tapAndSettle(tester, find.text('OK'));

    // Both taps land before the button is redrawn as busy.
    final give = tester.widget<FilledButton>(find.ancestor(of: _give, matching: find.byType(FilledButton))).onPressed!;
    give();
    give();
    await app.settle();

    final sent = app.sent('POST', ApiEndpoints.trainingPlans).single!;
    expect((sent['traineeId'], sent['startDate']), (kClientId, apiDate(start)));
    expect(find.byType(PlanBuilderScreen), findsNothing);
  });

  const reasons = {
    'Training.WeekProgram.Forbidden': 'week',
    'Training.MonthProgram.Forbidden': '30 days',
    'Training.ThreeDayPlan.Forbidden': '3',
    'Training.WeekPlan.Forbidden': 'week',
    'Training.FourWeekPlan.Forbidden': '4',
    'Training.PlanLength.Forbidden': 'length',
    'Training.Plan.Forbidden': 'has no package with you',
  };
  for (final MapEntry(key: code, value: words) in reasons.entries) {
    testWidgets('refused with $code: the coach reads why, and keeps the plan', (tester) async {
      t.adapter.onPost(ApiEndpoints.trainingPlans, respond: (_) => t.adapter.error(403, code: code));
      await _buildPlan(tester);
      await tapAndSettle(tester, _give);

      final said = tester.widget<Text>(find.descendant(of: find.byType(SnackBar), matching: find.byType(Text))).data!;
      expect(said, contains(words));
      expect(said, isNot("Couldn't save. Try again."));
      expect(find.text('First month'), findsOneWidget);
    });
  }
}

void _unsavedTests() {
  /// Presses back; the page must stay until the coach says "Leave".
  Future<void> backAsks(WidgetTester tester, String written) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    await tapAndSettle(tester, find.text('Stay'));
    expect(find.text(written), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Leave'));
    expect(find.text(written), findsNothing);
  }

  testWidgets('a plan', (tester) async {
    await _buildPlan(tester);
    await backAsks(tester, 'First month');
  });

  testWidgets('a workout; one that was not touched closes at once', (tester) async {
    t.adapter.onGet(ApiEndpoints.workouts, respond: (_) => t.adapter.ok(<Object>[]));
    final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.trainingWorkouts});
    await app.go(AppRoutes.workoutBuilder);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(app.at, AppRoutes.home);

    await app.go(AppRoutes.workoutBuilder);
    await fillFields(tester, {'Workout Name (English)': 'Pull Day'});
    await tester.pump();
    await backAsks(tester, 'Pull Day');
  });

  testWidgets('a program; opening it empty, or a saved one to read, is not unsaved work', (tester) async {
    t.adapter
      ..onGet(ApiEndpoints.workouts, respond: (_) => t.adapter.ok(<Object>[]))
      ..onGet(ApiEndpoints.programById(const ProgramId('prog-1')), respond: (_) => t.adapter.ok(Samples.program()));
    final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.trainingPrograms});
    for (final page in [AppRoutes.programBuilder, '${AppRoutes.programBuilder}/prog-1']) {
      await app.go(page);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(app.at, AppRoutes.home, reason: page);
    }

    await app.go(AppRoutes.programBuilder);
    await fillFields(tester, {'Program Name (English)': 'Strong in 8'});
    await tester.pump();
    await backAsks(tester, 'Strong in 8');
  });

  testWidgets("a client's intake form; the saved answers alone are not unsaved work", (tester) async {
    t.adapter.onGet(ApiEndpoints.gymMemberOnboarding(kGym, kClientMember),
        respond: (_) => t.adapter.ok({'memberId': kClientId, 'injuries': 'Left knee'}));
    final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.gymMemberRecords});
    await app.go('/clients/client-1/onboarding');
    expect(find.text('Left knee'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(app.at, AppRoutes.home);

    await app.go('/clients/client-1/onboarding');
    await fillFields(tester, {'Injuries': 'Both knees'});
    await tester.pump();
    await backAsks(tester, 'Both knees');
  });
}

void _earningsTests() {
  final path = ApiEndpoints.trainerEarnings(kTrainer);
  Future<CoachApp> open(WidgetTester tester) async {
    final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.gymFinance});
    await app.go(AppRoutes.earningsDashboard);
    return app;
  }

  testWidgets('each session shows its pay to the piastre, on the gym day it was held', (tester) async {
    t.adapter.onGet(path,
        respond: (_) => t.adapter.ok({
              'totalSessions': 3,
              'totalEarningsEgp': 187.5,
              'records': [
                {'sessionId': 's1', 'memberId': kClientId, 'rateApplied': 62.5, 'earnedAt': '2026-12-05T10:00:00'},
                {'sessionId': 's2', 'memberId': kClientId, 'rateApplied': 125, 'earnedAt': '2026-12-04T10:00:00'},
              ],
            }));
    await open(tester);
    expect(find.text('187.50 EGP'), findsOneWidget);
    expect(find.text('62.50 EGP'), findsOneWidget);
    expect(find.text('125 EGP'), findsOneWidget);
    expect(find.text('12/05/2026'), findsOneWidget);
  });

  testWidgets('that cannot load are never "0 EGP"; a month with none says so', (tester) async {
    var broken = true;
    t.adapter.onGet(path,
        respond: (_) =>
            broken ? t.adapter.error(500) : t.adapter.ok({'totalSessions': 0, 'totalEarningsEgp': 0, 'records': <Object>[]}));
    await open(tester);
    expect(find.text('0 EGP'), findsNothing);

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    // He may have trained clients all month: without a rate set by the gym none of it is counted.
    expect(find.text('No sessions counted this month. A session is counted once the gym has set your pay per session.'), findsOneWidget);
  });
}
