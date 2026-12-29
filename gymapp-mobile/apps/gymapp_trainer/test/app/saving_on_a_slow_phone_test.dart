import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// A gym in a basement: the answer takes seconds. The coach presses twice, presses back, touches
/// beside the sheet. What he saves goes out once and the app never turns black under him.
late TestApiClient t;

final _record = find.byKey(const ValueKey('record-session'));
final _recorded = find.text('Session recorded ✅');

void main() {
  setUp(() async {
    t = buildTestApiClient();
    t.adapter
      ..onPost(ApiEndpoints.sessionQuickLog,
          respond: (_) => t.adapter.ok({
                'sessionId': 'sess-1',
                'remainingSessions': 7,
                'alreadyLogged': false,
                'date': '2026-12-20',
                'startTime': '18:30:00',
              }))
      ..onGet(ApiEndpoints.traineePlans(kClientId), respond: (_) => t.adapter.ok({'active': null, 'history': <Object>[]}));
    await openPhoneStores();
  });
  group('recording a session', _recordTests);
  group('sending', _sendTests);
}

Future<void> _startRecording(WidgetTester tester) async {
  await tapAndSettle(tester, find.byKey(const ValueKey('log-session')).first);
  t.adapter.slowSaves = Completer();
  await tester.tap(_record);
  await tester.pump();
}

Future<void> _answer(WidgetTester tester) async {
  t.adapter.slowSaves!.complete();
  await tester.pumpAndSettle();
}

void _recordTests() {
  testWidgets('back and a touch beside the sheet wait; then the coach is told it was recorded', (tester) async {
    final app = await openCoachApp(tester, t);
    await _startRecording(tester);

    await tester.binding.handlePopRoute();
    await tester.tapAt(const Offset(215, 40));
    await tester.pump(const Duration(seconds: 1));
    expect(_record, findsOneWidget);

    await _answer(tester);
    expect(_recorded, findsOneWidget);
    await tapAndSettle(tester, find.text('Done'));
    expect(app.at, AppRoutes.home);
    expect(app.sent('POST', ApiEndpoints.sessionQuickLog), hasLength(1));
  });

  testWidgets('a sheet pulled away while it saves still ends in "recorded", over the home', (tester) async {
    final app = await openCoachApp(tester, t);
    await _startRecording(tester);
    final sheet = tester.getRect(find.byType(BottomSheet));
    await tester.flingFrom(sheet.topCenter + const Offset(0, 12), const Offset(0, 500), 2000);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(_record, findsNothing);

    await _answer(tester);
    expect(_recorded, findsOneWidget);
    await tapAndSettle(tester, find.text('Done'));
    expect(app.at, AppRoutes.home);
  });
}

void _sendTests() {
  testWidgets("a finished trial's plan goes out once however fast he taps, and Home stays", (tester) async {
    final trial = {...Samples.sessionPackage(), 'id': 'trial-1', 'isTrial': true, 'status': 'Exhausted', 'remainingSessions': 0};
    t.adapter
      ..onGet(ApiEndpoints.sessionPackages, respond: (_) => t.adapter.ok([trial]))
      ..onGet(ApiEndpoints.myClientPackages, respond: (_) => t.adapter.ok([trial]))
      ..onPost(ApiEndpoints.trialRecap('trial-1'), respond: (_) => t.adapter.noContent());
    final app = await openCoachApp(tester, t);
    await tapAndSettle(tester, find.text('Send plan').first);
    await tester.enterText(find.byType(TextField).last, 'Strong start');
    await tester.pump();

    await tester.tap(find.text('Send to client'));
    await tester.tap(find.text('Send to client'));
    await tester.pumpAndSettle();

    expect(app.sent('POST', ApiEndpoints.trialRecap('trial-1')), hasLength(1));
    expect(app.at, AppRoutes.home);
    expect(find.text('Send to client'), findsNothing);
  });
}
