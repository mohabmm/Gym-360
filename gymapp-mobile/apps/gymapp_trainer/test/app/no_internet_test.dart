import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/core/router.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// A coach on the gym floor: a basement, or a Wi-Fi that leads nowhere.
late TestApiClient t;

final _line = find.text('No internet. Connect to Wi-Fi or mobile data.');

Future<void> _keepProfile() =>
    Hive.box<dynamic>(StorageKeys.userBox).put(StorageKeys.cachedUser, UserModel.fromJson(Samples.trainerUser()).toJson());

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores();
  });

  Future<void> close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

  testWidgets('signed in, with no net: home opens, not the sign-in screen, and says what is missing', (tester) async {
    await _keepProfile();
    t.net.network = false;
    final app = await openCoachApp(tester, t);

    expect(app.at, AppRoutes.home);
    expect(_line, findsOneWidget);
    await close(tester);
  });

  testWidgets('signed in, on a Wi-Fi with no internet: home opens at once', (tester) async {
    await _keepProfile();
    t.net.internet = false;
    final app = await openCoachApp(tester, t, still: false);

    expect(app.container.read(authProvider).status, AuthStatus.authenticated);
    expect(app.at, AppRoutes.home);
    expect(find.text('Connected, but there is no internet. Try another network or a spot with better signal.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('signed out: a press on sign in says there is no net, and what was typed stays', (tester) async {
    t = buildTestApiClient(session: TestSession.anonymous);
    t.net.network = false;
    await openCoachApp(tester, t);
    expect(_line, findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'omar@gym.eg');
    await tester.enterText(find.byType(TextField).at(1), 'secret-1');
    await tester.tap(find.byType(AppButton).first);
    await tester.pumpAndSettle();

    expect(find.text('No internet. Connect and try again.'), findsOneWidget);
    expect(find.text('omar@gym.eg'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the net comes back: the page in front is read again by itself', (tester) async {
    final app = await openCoachApp(tester, t);
    await app.go('/clients/client-1');
    t.net.drop();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(_line, findsOneWidget);
    expect(find.byKey(const ValueKey('active-package-card')), findsOneWidget, reason: 'what is on screen stays');

    t.adapter.recorded.clear();
    t.net.join();
    await app.settle();
    expect(find.text('Back online.'), findsOneWidget);
    expect(app.sent('GET', ApiEndpoints.myClientPackages), isNotEmpty);
    await tester.pump(const Duration(seconds: 3)); // the good news goes
    await app.settle();
    expect(find.text('Back online.'), findsNothing);
  });
}
