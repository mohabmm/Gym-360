import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// The desk sells, renews and changes things while the coach's app is open: what he opens, or comes
/// back to, is what is true now.
late TestApiClient t;

/// What the server says of Mona's package right now.
late Map<String, Object> _package;

final _button = find.byKey(const ValueKey('log-session'));
final _card = find.byKey(const ValueKey('active-package-card'));
final _finished = find.byKey(const ValueKey('package-finished-notice'));

bool _canRecord(WidgetTester tester) => tester.widget<ButtonStyleButton>(_button.first).onPressed != null;

void _packageHas(int left) =>
    _package = {'remainingSessions': left, 'usedSessions': 10 - left, 'status': left == 0 ? 'Exhausted' : 'Active'};

void main() {
  setUp(() async {
    t = buildTestApiClient();
    _packageHas(0);
    t.adapter
      ..onGet(ApiEndpoints.traineePlans(kClientId), respond: (_) => t.adapter.ok({'active': null, 'history': <Object>[]}))
      ..onGet(ApiEndpoints.myClientPackages, respond: (_) => t.adapter.ok([{...Samples.sessionPackage(), ..._package}]))
      ..onGet(ApiEndpoints.sessionPackages, respond: (_) => t.adapter.ok([{...Samples.sessionPackage(), ..._package}]));
    await openPhoneStores();
  });

  testWidgets("the desk renewed while the app was open: the client's page opens ready to record", (tester) async {
    final app = await openCoachApp(tester, t);
    _packageHas(8);

    await app.go('/clients/client-1');

    expect(_card, findsOneWidget);
    expect(_finished, findsNothing);
    expect(_canRecord(tester), isTrue);
  });

  testWidgets('renewed while the page is open: coming back to the app is enough', (tester) async {
    final app = await openCoachApp(tester, t);
    await app.go('/clients/client-1');
    expect(_finished, findsOneWidget);
    expect(_card, findsNothing);

    _packageHas(8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await app.settle();

    expect(_card, findsOneWidget);
    expect(_finished, findsNothing);
    expect(_canRecord(tester), isTrue);
  });

  testWidgets('back from a client to the home, and from tab to tab, the lists are read again', (tester) async {
    final app = await openCoachApp(tester, t);
    await app.go('/clients/client-1');
    _packageHas(8);
    await app.back();
    expect(app.at, AppRoutes.home);
    expect(_canRecord(tester), isTrue);

    _packageHas(5);
    await tapAndSettle(tester, find.byIcon(Icons.people_outline).last);
    expect(find.textContaining('5 of 10'), findsOneWidget);
  });

  testWidgets('the card and the button never disagree: both read the same package', (tester) async {
    final app = await openCoachApp(tester, t);
    t.adapter.recorded.clear();

    await app.go('/clients/client-1');

    expect(app.sent('GET', ApiEndpoints.sessionPackages), isEmpty, reason: 'no second list to disagree with');
  });
}
