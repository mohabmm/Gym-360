import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/communication/presentation/providers/communication_providers.dart';

import '../features/home/journey_fixtures.dart';
import '../integration/helpers/mock_http_adapter.dart';
import '../integration/helpers/test_api_client.dart';
import '../phone/phone_harness.dart';

/// What the member reads when an action failed and the screen has no better sentence.
const failedAr = 'حصلت مشكلة. جرّب تاني بعد شوية.';

/// Member m1 of gym g1 on one screen of the app, in Arabic, over a server the test answers for.
/// The screen is opened from a start page, so a screen that closes itself leaves [closed] behind;
/// a screen that goes on to another one leaves [wentTo] that address.
class MemberScreen {
  final TestApiClient _client = buildTestApiClient(session: const TestSession(userId: 'm1', gymId: 'g1'));

  MockHttpAdapter get server => _client.adapter;

  static final closed = find.text('start page');
  static Finder wentTo(String path) => find.text('page $path');

  /// [next] are the real screens this one goes on to; any other address is an empty page.
  Future<void> open(
    WidgetTester tester,
    Widget screen, {
    List<Override> overrides = const [],
    Map<String, Widget> next = const {},
  }) async {
    tester.view.physicalSize = const Size(590, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(_client.apiClient),
        authProvider.overrideWith(SignedInMember.new),
        featureFlagServiceProvider.overrideWithValue(FakeFlags()),
        chatRealtimeProvider.overrideWithValue(null),
        ...overrides,
      ],
      child: MaterialApp.router(
        routerConfig: _routerTo({'/screen': screen, ...next}),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    ));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, closed);
  }

  static GoRouter _routerTo(Map<String, Widget> screens) => GoRouter(
        routes: [
          GoRoute(
            path: '/',
            // The app always knows who is signed in before it shows a screen.
            builder: (context, _) => Consumer(builder: (context, ref, _) {
              ref.watch(authProvider);
              return Scaffold(
                body: TextButton(onPressed: () => context.push('/screen'), child: const Text('start page')),
              );
            }),
          ),
          for (final MapEntry(key: path, value: screen) in screens.entries) GoRoute(path: path, builder: (_, __) => screen),
        ],
        errorBuilder: (_, state) => Text('page ${state.uri}', textDirection: TextDirection.ltr),
      );

  /// The bodies of every [method] sent to [path], in order.
  List<dynamic> sent(String method, String path) =>
      [for (final r in server.recorded) if (r.method == method && r.path == path) r.body];
}

/// Taps [target] and waits for what it starts.
Future<void> tapAndSettle(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Types each value into the field with that label.
Future<void> fillFields(WidgetTester tester, Map<String, String> values) async {
  final fields = find.byWidgetPredicate((w) => w is AppTextField || w is AppPasswordField || w is TextField);
  for (final MapEntry(key: label, value: text) in values.entries) {
    await tester.enterText(find.ancestor(of: find.text(label), matching: fields).first, text);
  }
}
