import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// A session done with the phone in hand, in the whole coach app: the sets written during it, ending
/// it, and the page after it. What the coach wrote must reach the server or be said to be missing.
const _session = SessionId('session-1');
final _logs = ApiEndpoints.sessionExerciseLogs(_session);

late TestApiClient t;

/// The session as the server has it.
late String _status;

Future<CoachApp> _openLive(WidgetTester tester) async {
  final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.schedulingBooking});
  await app.go('/sessions/session-1/live');
  return app;
}

Future<void> _addSet(WidgetTester tester, Map<String, String> values) async {
  await tapAndSettle(tester, find.text('Add Set'));
  await fillFields(tester, values);
  await tapAndSettle(tester, find.text('Log'));
}

Future<void> _complete(WidgetTester tester) async {
  await tapAndSettle(tester, find.text('Complete Session'));
  await tapAndSettle(tester, find.text('Yes, complete'));
}

/// The sets sent for each exercise: "Squat 12@60 10@70".
List<String> _sentSets(CoachApp app) => [
      for (final item in app.sent('POST', _logs).last!['items'] as List)
        '${(item as Map)['exerciseName']} ${[
          for (final s in item['setEntries'] as List) '${(s as Map)['reps']}@${s['weight']}'
        ].join(' ')}',
    ];

void main() {
  setUp(() async {
    t = buildTestApiClient();
    _status = 'InProgress';
    await openPhoneStores();
    t.adapter
      ..onGet(ApiEndpoints.sessionById(_session), respond: (_) => t.adapter.ok({...Samples.session(), 'status': _status}))
      ..onPost(ApiEndpoints.sessionStart(_session), respond: (_) => t.adapter.noContent())
      ..onPost(_logs, respond: (_) => t.adapter.noContent());
  });
  group('ending a live session', _endingTests);
  group('the page after a session', _afterTests);
}

void _endingTests() {
  testWidgets('sends every set, even when the answer to "complete" was lost on the way', (tester) async {
    t.adapter.onPost(ApiEndpoints.sessionComplete(_session), respond: (_) {
      _status = 'Completed';
      return t.adapter.error(500);
    });
    final app = await _openLive(tester);
    await _addSet(tester, {'Exercise': 'Squat', 'Reps': '12', 'Weight (kg)': '60'});
    await _addSet(tester, {'Exercise': 'Squat', 'Reps': '10', 'Weight (kg)': '70'});

    await _complete(tester);

    expect(_sentSets(app), ['Squat 12@60.0 10@70.0']);
    expect(app.at, '/sessions/session-1/log');
  });

  testWidgets('a refused "complete" keeps the coach here with the sets', (tester) async {
    t.adapter.onPost(ApiEndpoints.sessionComplete(_session), respond: (_) => t.adapter.error(500));
    final app = await _openLive(tester);
    await _addSet(tester, {'Exercise': 'Squat', 'Reps': '12'});

    await _complete(tester);

    expect((app.at, find.text('Squat').evaluate().length), ('/sessions/session-1/live', 1));
    expect(app.sent('POST', _logs), isEmpty);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('an eleventh set of one exercise is refused when it is written, not dropped when it is saved', (tester) async {
    await _openLive(tester);
    for (var i = 0; i < 10; i++) {
      await _addSet(tester, {'Exercise': 'Squat', 'Reps': '5'});
    }
    expect(find.byType(SnackBar), findsNothing);
    await _addSet(tester, {'Exercise': 'Squat', 'Reps': '5'});
    expect(find.text('One exercise can have 10 sets at most.'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Squat', skipOffstage: false), findsNWidgets(10));
    await _addSet(tester, {'Exercise': 'Bench', 'Reps': '5'});
    expect(find.widgetWithText(ListTile, 'Bench', skipOffstage: false), findsOneWidget);
  });

  testWidgets('leaving with only a note written asks first', (tester) async {
    final app = await _openLive(tester);
    await fillFields(tester, {'Session Notes': 'His knee hurts'});
    await tester.pump(const Duration(seconds: 1));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    await tapAndSettle(tester, find.text('Stay'));
    expect(app.at, '/sessions/session-1/live');
  });
}

void _afterTests() {
  setUp(() => t.adapter
    ..onPost(ApiEndpoints.sessionTrainerLog(_session), respond: (_) => t.adapter.noContent())
    ..onGet(_logs, respond: (_) => t.adapter.ok(<Object>[])));

  Future<CoachApp> openLog(WidgetTester tester) async {
    final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.schedulingBooking});
    await app.go('/sessions/session-1/log');
    await tapAndSettle(tester, find.widgetWithText(TextButton, 'Exercise'));
    return app;
  }

  testWidgets('leaving with something written that is not saved asks first; with nothing written it does not', (tester) async {
    final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.schedulingBooking});
    await app.go('/sessions/session-1/log');
    await tapAndSettle(tester, find.text('Go to Dashboard'));
    expect(app.at, AppRoutes.home);

    await app.go('/sessions/session-1/log');
    await fillFields(tester, {'Notes': 'Start with the bench'});
    await tester.pump();
    for (final leave in [() => tester.tap(find.text('Go to Dashboard')), tester.binding.handlePopRoute]) {
      await leave();
      await tester.pumpAndSettle();
      expect(find.text('Leave without saving?'), findsOneWidget);
      await tapAndSettle(tester, find.text('Stay'));
      expect(app.at, '/sessions/session-1/log');
    }
    await tapAndSettle(tester, find.text('Go to Dashboard'));
    await tapAndSettle(tester, find.text('Leave'));
    expect(app.at, AppRoutes.home);
  });

  testWidgets('an exercise with its reps left empty is not saved as one rep', (tester) async {
    final app = await openLog(tester);
    await fillFields(tester, {'Exercise name': 'Squat', 'Reps': ''});
    await tapAndSettle(tester, find.text('Close Session'));
    expect(find.text('One exercise has no sets or reps. Write them.'), findsOneWidget);
    expect(app.sent('POST', ApiEndpoints.sessionTrainerLog(_session)), isEmpty);

    await fillFields(tester, {'Reps': '15'});
    await tapAndSettle(tester, find.text('Close Session'));
    final item = (app.sent('POST', _logs).single!['items'] as List).single as Map;
    expect((item['exerciseName'], item['sets'], item['reps']), ('Squat', 3, '15'));
    expect(app.at, AppRoutes.home);
  });
}
