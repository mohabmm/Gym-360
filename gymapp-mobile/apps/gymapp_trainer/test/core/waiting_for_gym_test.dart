import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/pending_approval_screen.dart';

import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';
import '../phone/phone_harness.dart';

/// A coach who registered alone is in no gym. The app crashed on the empty memberships list
/// at start, or opened with every screen empty. They now wait on a screen that says why.
void main() {
  late TestApiClient t;
  late ProviderContainer container;

  /// The coach's profile as the server sends it before any gym took them in.
  Map<String, dynamic> noGymYet() => {...Samples.trainerUser(), 'gymId': null, 'gymName': null, 'gymMemberships': <Object>[]};

  Map<String, dynamic> authResponseOf(Map<String, dynamic> user) => {...Samples.authResponse(), 'user': user};

  /// What the server answers to "who am I" from now on: a profile, or null for "unavailable".
  Map<String, dynamic>? Function() profile = () => null;
  void serverProfile(Map<String, dynamic>? Function() user) => profile = user;

  /// A fresh install (nobody signed in), or a phone that still holds a login from before.
  Future<ProviderContainer> containerFor({bool savedLogin = false}) async {
    t = buildTestApiClient(session: const TestSession(gymId: ''));
    if (!savedLogin) await t.storage.clearAll();
    final c = ProviderContainer(overrides: [
      secureStorageProvider.overrideWithValue(t.storage),
      apiClientProvider.overrideWithValue(t.apiClient),
      telemetryServiceProvider.overrideWithValue(
          TelemetryService(appName: 'test', baseUrl: 'https://telemetry.invalid', storage: t.storage, enabled: false)),
    ]);
    addTearDown(c.dispose);
    t.adapter.onGet(ApiEndpoints.profile, respond: (_) {
      final user = profile();
      return user == null ? t.adapter.error(503, code: 'UNAVAILABLE', message: 'upstream connect error') : t.adapter.ok(user);
    });
    return c;
  }

  /// Lets the start-up check of the saved login finish.
  Future<void> appStarted() async {
    container.read(authProvider);
    await pumpEventQueue();
  }

  AuthNotifier auth() => container.read(authProvider.notifier);

  Future<void> signInWithoutGym() async {
    t.adapter.onPost(ApiEndpoints.login, respond: (_) => t.adapter.ok(authResponseOf(noGymYet())));
    await auth().login('coach@test.local', 'p@ss1234');
  }

  setUp(() async {
    container = await containerFor();
    await appStarted();
  });

  final waysIn = <String, Future<void> Function()>{
    'signing in': signInWithoutGym,
    'registering': () async {
      t.adapter.onPost(ApiEndpoints.register, respond: (_) => t.adapter.ok(authResponseOf(noGymYet())));
      await auth().register(const RegisterRequest(
        email: 'coach@test.local',
        password: 'p@ss1234',
        firstName: 'Omar',
        lastName: 'Hassan',
        phone: '+201000000001',
        role: 'Trainer',
        dataProcessingConsent: true,
      ));
    },
    'reopening the app': () async {
      container = await containerFor(savedLogin: true);
      serverProfile(noGymYet);
      await appStarted();
    },
  };

  for (final MapEntry(key: way, value: enter) in waysIn.entries) {
    test('$way with no gym yet lands on the waiting screen, not in an empty app', () async {
      await enter();

      expect(container.read(authProvider).status, AuthStatus.pending);
      expect(container.read(authProvider).user?.email, 'coach@test.local');
      expect(container.read(activeGymIdProvider), isNull);
    });
  }

  test('checking again after a gym took the coach in opens the app in that gym', () async {
    await signInWithoutGym();
    serverProfile(Samples.trainerUser);

    expect(await auth().recheckApproval(), isTrue);

    expect(container.read(authProvider).status, AuthStatus.authenticated);
    expect(container.read(activeGymIdProvider), 'gym-1');
  });

  testWidgets('the waiting screen fits a small phone, re-checks on a pull down and signs out', (tester) async {
    await tester.runAsync(signInWithoutGym);
    serverProfile(noGymYet);
    await pumpOnPhone(tester, UncontrolledProviderScope(container: container, child: const PendingApprovalScreen()));
    expect(tester.takeException(), isNull);
    expect(find.text('حسابك مستني موافقة الجيم'), findsOneWidget);

    await tester.fling(find.byType(SingleChildScrollView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('لسه الجيم ما ضافكش. جرّب كمان شوية.'), findsOneWidget);

    serverProfile(() => null);
    await tester.ensureVisible(find.byKey(const ValueKey('check-approval')));
    await tester.tap(find.byKey(const ValueKey('check-approval')));
    await tester.pumpAndSettle();
    expect(find.text('ما قدرناش نتأكد دلوقتي. جرّب تاني.'), findsOneWidget, reason: 'never the raw server text');
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.byKey(const ValueKey('sign-out')));
    await tester.tap(find.byKey(const ValueKey('sign-out')));
    await tester.pumpAndSettle();
    expect(container.read(authProvider).status, AuthStatus.unauthenticated);
  });
}
