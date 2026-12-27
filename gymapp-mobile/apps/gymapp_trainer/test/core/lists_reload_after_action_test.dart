import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/coach_lists.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/home/presentation/screens/trainer_home_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/booking_requests_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/pt_coach_widgets.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/live_session_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/post_session_log_screen.dart';

import '../integration/helpers/coach_lists_server.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/signed_in_coach.dart';
import '../integration/helpers/test_api_client.dart';
import '../phone/phone_harness.dart';

const _session = SessionId('session-1');

/// Where the coach is, and what they do there.
typedef _Action = ({Widget page, Future<void> Function(WidgetTester) act});

final _actions = <String, _Action>{
  'accepting a booking request': (
    page: const BookingRequestsScreen(),
    act: (tester) => tapAndSettle(tester, find.text('Accept')),
  ),
  'recording a session': (
    page: const Scaffold(body: QuickLogButton(memberId: kClientId)),
    act: (tester) async {
      await tapAndSettle(tester, find.byKey(const ValueKey('log-session')));
      await tapAndSettle(tester, find.byKey(const ValueKey('record-session')));
    },
  ),
  'completing a live session': (
    page: const LiveSessionScreen(sessionId: 'session-1'),
    act: (tester) async {
      await tapAndSettle(tester, find.text('Complete Session'));
      await tapAndSettle(tester, find.text('Yes, complete'));
    },
  ),
  'closing the session log': (
    page: const PostSessionLogScreen(sessionId: 'session-1'),
    act: (tester) => tapAndSettle(tester, find.text('Close Session')),
  ),
  'pulling down on Home': (
    page: const TrainerHomeScreen(),
    act: (tester) async {
      await tester.fling(find.text('My clients'), const Offset(0, 1200), 1000);
      await tester.pumpAndSettle();
    },
  ),
};

/// The server takes every action above.
TestApiClient _server() {
  final t = buildTestApiClient();
  t.adapter
    ..onGet(ApiEndpoints.sessionById(_session), respond: (_) => t.adapter.ok(Samples.session()))
    ..onPost(ApiEndpoints.sessionQuickLog,
        respond: (_) => t.adapter.ok({'sessionId': 'session-1', 'remainingSessions': 3, 'alreadyLogged': false}));
  for (final path in [
    '${ApiEndpoints.sessionById(_session)}/confirm',
    ApiEndpoints.sessionStart(_session),
    ApiEndpoints.sessionComplete(_session),
    ApiEndpoints.sessionTrainerLog(_session),
  ]) {
    t.adapter.onPost(path, respond: (_) => t.adapter.noContent());
  }
  return t;
}

/// Each action reloaded only some of what Home and "My clients" show, so the rest (sessions left,
/// "no plan yet", "went quiet", today's schedule) stayed old until the app was reopened.
void main() {
  for (final MapEntry(key: name, value: action) in _actions.entries) {
    testWidgets('$name reloads everything Home and My clients show', (tester) async {
      final server = CoachListsServer();
      final container = (await tester.runAsync(() => signedInCoach(_server(), overrides: [
            ...server.lists,
            featureFlagServiceProvider.overrideWithValue(PtFlags()),
            testModeProvider.overrideWith((ref) => false),
            pendingBookingRequestsProvider.overrideWith((ref) async => [monasSession()]),
          ])))!;
      addTearDown(container.dispose);
      // Home and "My clients" are open behind the page, so their lists stay loaded.
      for (final list in coachListProviders) {
        container.listen(list as ProviderListenable<Object?>, (_, __) {});
      }
      await pumpCoachPage(tester, container, action.page);
      expect(server.loads.values, everyElement(1));

      await action.act(tester);

      expect(server.loads, CoachListsServer.everyListTwice);
    });
  }
}
