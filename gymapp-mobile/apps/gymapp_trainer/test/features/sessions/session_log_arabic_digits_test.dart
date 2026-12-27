import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/live_session_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/post_session_log_screen.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/sample_payloads.dart';
import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';

const _session = SessionId('session-1');

/// Opens [page] for a server that takes everything a session sends.
Future<TestApiClient> _open(WidgetTester tester, Widget page) async {
  final t = buildTestApiClient();
  t.adapter.onGet(ApiEndpoints.sessionById(_session), respond: (_) => t.adapter.ok(Samples.session()));
  t.adapter.onGet(ApiEndpoints.sessionExerciseLogs(_session), respond: (_) => t.adapter.ok(<Object>[]));
  for (final path in [
    ApiEndpoints.sessionStart(_session),
    ApiEndpoints.sessionComplete(_session),
    ApiEndpoints.sessionTrainerLog(_session),
    ApiEndpoints.sessionExerciseLogs(_session),
  ]) {
    t.adapter.onPost(path, respond: (_) => t.adapter.noContent());
  }
  final container = (await tester.runAsync(() => signedInCoach(t, overrides: [
        testModeProvider.overrideWith((ref) => false),
        clientNameByIdProvider.overrideWithValue(const {}),
      ])))!;
  addTearDown(container.dispose);
  await pumpCoachPage(tester, container, page);
  return t;
}

/// The one exercise that was sent to the server.
Map<String, dynamic> _sentExercise(TestApiClient t) {
  final sent = t.requestWhere(method: 'POST', path: ApiEndpoints.sessionExerciseLogs(_session)).bodyAsMap!;
  return Map<String, dynamic>.from((sent['items'] as List).single as Map);
}

/// Sets, reps and weight typed on an Arabic keyboard (٠-٩) were dropped or read as "no value", so
/// the session was saved with the wrong numbers.
void main() {
  testWidgets('session log: sets, reps and weight typed in ٠-٩ are sent as numbers', (tester) async {
    final t = await _open(tester, const PostSessionLogScreen(sessionId: 'session-1'));
    await tapAndSettle(tester, find.text('Exercise'));

    await fillFields(tester, {'Exercise name': 'Squat', 'Sets': '٤', 'Reps': '١٢', 'Weight (kg)': '٢٢٫٥'});
    await tapAndSettle(tester, find.text('Close Session'));

    final sent = _sentExercise(t);
    expect((sent['sets'], sent['reps'], sent['weight']), (4, '12', 22.5));
  });

  testWidgets('live session: reps and weight typed in ٠-٩ are sent as numbers', (tester) async {
    final t = await _open(tester, const LiveSessionScreen(sessionId: 'session-1'));
    await tapAndSettle(tester, find.text('Add Set'));

    await fillFields(tester, {'Exercise': 'Squat', 'Reps': '١٥', 'Weight (kg)': '٢٢٫٥'});
    await tapAndSettle(tester, find.text('Log'));
    await tapAndSettle(tester, find.text('Complete Session'));
    await tapAndSettle(tester, find.text('Yes, complete'));

    expect(_sentExercise(t)['setEntries'], [
      {'reps': 15, 'weight': 22.5},
    ]);
  });
}
