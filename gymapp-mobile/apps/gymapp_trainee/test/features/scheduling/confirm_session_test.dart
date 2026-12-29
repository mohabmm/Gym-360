import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_session_widgets.dart';

import '../../integration/helpers/let_network_answer.dart';
import '../../integration/helpers/test_api_client.dart';
import '../../integration/helpers/mock_http_adapter.dart';
import '../../phone/phone_harness.dart';
import '../../phone/session_fixtures.dart';

SessionModel _waiting(String id, DateTime at) => loggedSession(id, at, confirmation: 'Pending');

/// The "confirm your sessions" card over a server that lists [sessions] and answers the member's
/// confirm or "not me"; [accepts] off is a server that refuses.
class _Card {
  final TestApiClient api = buildTestApiClient();
  List<SessionModel> sessions;
  int loads = 0;

  _Card(this.sessions, {bool accepts = true}) {
    for (final s in sessions) {
      for (final path in [ApiEndpoints.sessionMemberConfirm(s.id), ApiEndpoints.sessionMemberDispute(s.id)]) {
        api.adapter.onPost(path, respond: (_) => accepts ? api.adapter.ok(null) : api.adapter.error(500));
      }
    }
  }

  List<RecordedRequest> get sent => api.adapter.recorded;

  Future<void> show(WidgetTester tester) => PhoneScene(
        const Scaffold(body: SingleChildScrollView(child: ConfirmSessionsCard())),
        overrides: [
          apiClientProvider.overrideWithValue(api.apiClient),
          mySessionsAllProvider.overrideWith((ref) async {
            loads++;
            return sessions;
          }),
        ],
      ).show(tester, Phone.iphone);

  /// The coach logs [session] while the card is on screen, and the push reloads the list.
  Future<void> coachLogs(WidgetTester tester, SessionModel session) async {
    sessions = [...sessions, session];
    ProviderScope.containerOf(tester.element(find.byType(ConfirmSessionsCard))).invalidate(mySessionsAllProvider);
    await letNetworkAnswer(tester);
  }
}

final _monday = _waiting('mon', DateTime(2026, 11, 9, 18));
final _wednesday = _waiting('wed', DateTime(2026, 11, 11, 18));

void main() {
  group('the member says yes', _confirmTests);
  group('the member says "not me"', _disputeTests);
  group('what waits for the member', _listTests);
}

void _confirmTests() {
  testWidgets('one tap confirms that session and asks the server for the list again', (tester) async {
    final card = _Card([_monday]);
    await card.show(tester);

    await tester.tap(find.text('تأكيد'));
    await letNetworkAnswer(tester);

    expect(card.sent.single.path, ApiEndpoints.sessionMemberConfirm('mon'));
    expect(find.text('تم تأكيد الحصة'), findsOneWidget);
    expect(card.loads, 2, reason: 'the card must stop asking about a session already confirmed');
  });

  testWidgets('two quick taps confirm once', (tester) async {
    final card = _Card([_monday]);
    await card.show(tester);

    await tester.tap(find.text('تأكيد'));
    await tester.pump();
    await tester.tap(find.text('تأكيد'), warnIfMissed: false);
    await letNetworkAnswer(tester);

    expect(card.sent, hasLength(1));
  });

  testWidgets('when the server refuses, the member is told and can try again', (tester) async {
    final card = _Card([_monday], accepts: false);
    await card.show(tester);

    await tester.tap(find.text('تأكيد'));
    await letNetworkAnswer(tester);

    expect(find.text('ماقدرناش نبعت ردك. جرّب تاني.'), findsOneWidget);
    expect(find.text('تم تأكيد الحصة'), findsNothing);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });
}

void _disputeTests() {
  testWidgets('the reason typed reaches the desk with that session', (tester) async {
    final card = _Card([_monday]);
    await card.show(tester);

    await tester.tap(find.text('ماحضرتش'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' كنت مسافر ');
    await tester.tap(find.text('إرسال'));
    await letNetworkAnswer(tester);

    expect(card.sent.single.path, ApiEndpoints.sessionMemberDispute('mon'));
    expect(card.sent.single.bodyAsMap, {'reason': 'كنت مسافر'});
    expect(find.text('تم إبلاغ الاستقبال'), findsOneWidget);
  });

  testWidgets('backing out of the question sends nothing', (tester) async {
    final card = _Card([_monday]);
    await card.show(tester);

    await tester.tap(find.text('ماحضرتش'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء'));
    await letNetworkAnswer(tester);

    expect(card.sent, isEmpty);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });

  // A dispute gives the session back to the package: on the wrong one, the coach loses a
  // session that was really given.
  testWidgets('a session logged while the member writes the reason does not take the dispute', (tester) async {
    final card = _Card([_monday, _wednesday]);
    card.sessions = [_monday];
    await card.show(tester);

    await tester.tap(find.text('ماحضرتش'));
    await tester.pumpAndSettle();
    await card.coachLogs(tester, _wednesday);
    await tester.tap(find.text('إرسال'));
    await letNetworkAnswer(tester);

    expect(card.sent.single.path, ApiEndpoints.sessionMemberDispute('mon'));
  });
}

void _listTests() {
  // Five waited in the list of sessions, the card showed three and said nothing of the others.
  testWidgets('more than three waiting: three at a time, and how many come after them', (tester) async {
    await _Card([for (var day = 9; day < 14; day++) _waiting('s$day', DateTime(2026, 11, day, 18))]).show(tester);

    expect(find.text('تأكيد'), findsNWidgets(3));
    expect(find.text('وبعدهم حصتين كمان'), findsOneWidget);
  });

  testWidgets('the hour is written the way people say it (6:00 م), not 18:00', (tester) async {
    await _Card([_monday]).show(tester);

    expect(find.textContaining('6:00 م'), findsOneWidget);
    expect(find.textContaining('18:00'), findsNothing);
  });

  testWidgets('only sessions still waiting are asked about, the newest first', (tester) async {
    final card = _Card([_monday, loggedSession('done', DateTime(2026, 11, 10)), _wednesday]);
    await card.show(tester);

    expect(find.text('تأكيد'), findsNWidgets(2));
    final wed = tester.getTopLeft(find.textContaining('11 نوفمبر')).dy;
    final mon = tester.getTopLeft(find.textContaining('9 نوفمبر')).dy;
    expect(wed, lessThan(mon));
  });

  testWidgets('with nothing to confirm there is no card', (tester) async {
    await _Card([loggedSession('done', DateTime(2026, 11, 10))]).show(tester);

    expect(find.text('أكّد حصصك'), findsNothing);
  });
}
