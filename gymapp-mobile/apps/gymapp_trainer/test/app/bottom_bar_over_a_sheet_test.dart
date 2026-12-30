import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/test_api_client.dart';

/// A sheet covers the page but not the bar at the bottom. A tab pressed there changed the page
/// under the sheet and the sheet stayed, so the coach saw nothing happen.
late TestApiClient t;

final _sheet = find.byKey(const ValueKey('record-session'));

const _failed = 'Could not record the session, please try again';

Finder _tab(String name) => find.descendant(of: find.byType(NavigationBar), matching: find.text(name));

/// "Record a session" for a client, opened from [from].
Future<CoachApp> _openSheet(WidgetTester tester, {String from = 'Clients'}) async {
  final app = await openCoachApp(tester, t);
  await tapAndSettle(tester, _tab(from));
  await tapAndSettle(tester, find.byKey(const ValueKey('log-session')).first);
  expect(_sheet, findsOneWidget);
  return app;
}

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores();
  });

  for (final (from, tab, address) in const [
    ('Clients', 'Home', AppRoutes.home),
    ('Clients', 'More', AppRoutes.more),
    ('Home', 'Clients', AppRoutes.clients),
    ('Clients', 'Clients', AppRoutes.clients),
  ]) {
    testWidgets('"$tab" closes a sheet opened from "$from" and shows its own page', (tester) async {
      final app = await _openSheet(tester, from: from);

      await tapAndSettle(tester, _tab(tab));

      expect(app.at, address);
      expect(_sheet, findsNothing);
      expect(app.sent('POST', ApiEndpoints.sessionQuickLog), isEmpty, reason: 'nothing is recorded');
    });
  }

  // On the web the browser's own Back, or a link, moves the app without the bar being pressed.
  testWidgets('any other way to another tab opens its page with no sheet over it', (tester) async {
    final app = await _openSheet(tester);

    app.container.read(routerProvider).go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect((app.at, _sheet.evaluate().length), (AppRoutes.home, 0));
  });

  testWidgets('a session on its way is not left before its answer: a refusal is still read', (tester) async {
    t.adapter.onPost(ApiEndpoints.sessionQuickLog, respond: (_) => t.adapter.rawResponse(500, <String, dynamic>{}));
    final app = await _openSheet(tester);
    t.adapter.slowSaves = Completer();
    await tester.tap(_sheet);
    await tester.pump();

    await tester.tap(_tab('Home'));
    await tester.pump(const Duration(seconds: 1));
    expect(app.at, AppRoutes.clients, reason: 'it waits for its answer, like Back does');

    t.adapter.slowSaves!.complete();
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    await tapAndSettle(tester, _tab('Home'));
    expect((app.at, _sheet.evaluate().length), (AppRoutes.home, 0));
    expect(find.text(_failed), findsNothing, reason: 'it was read in the sheet: it is not said twice');
  });

  testWidgets('a session refused after the app went to another page is told there', (tester) async {
    t.adapter.onPost(ApiEndpoints.sessionQuickLog, respond: (_) => t.adapter.rawResponse(500, <String, dynamic>{}));
    final app = await _openSheet(tester);
    t.adapter.slowSaves = Completer();
    await tester.tap(_sheet);
    await tester.pump();
    app.container.read(routerProvider).go(AppRoutes.home);
    await tester.pump(const Duration(seconds: 1));
    expect(_sheet, findsNothing);

    t.adapter.slowSaves!.complete();
    await tester.pumpAndSettle();

    expect(find.text(_failed), findsOneWidget);
  });
}
