import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/feature_flags.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/login_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/record_session/recorded_balances.dart';

import '../integration/helpers/fake_secure_storage.dart';
import '../integration/helpers/mock_http_adapter.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// When the server ended the session the app stayed on error screens: nothing told it to sign
/// out. And signing out by hand left the old gym and flags behind for the next sign-in.
void main() {
  late FakeSecureStorage storage;
  late MockHttpAdapter adapter;
  late ProviderContainer container;

  /// The app's own API client (with its real "session ended" wiring) on a fake server.
  ProviderContainer appContainer() {
    final c = ProviderContainer(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      telemetryServiceProvider.overrideWithValue(_noTelemetry(storage)),
    ]);
    addTearDown(c.dispose);
    c.read(apiClientProvider).dio.httpClientAdapter = adapter;
    return c;
  }

  setUp(() {
    storage = FakeSecureStorage();
    adapter = MockHttpAdapter()
      ..onPost(ApiEndpoints.login, respond: (_) => adapter.ok(Samples.authResponse()))
      // From here on the server refuses this login and will not renew it.
      ..onGet(ApiEndpoints.coachPlanOverview, respond: (_) => adapter.error(401, code: 'UNAUTHORIZED'))
      ..onPost(ApiEndpoints.refreshToken, respond: (_) => adapter.error(401, code: 'INVALID_REFRESH_TOKEN'));
    container = appContainer();
  });

  Future<void> signIn(ProviderContainer c) => c.read(authProvider.notifier).login('coach@test.local', 'p@ss1234');

  Future<void> serverEndsTheSession(ProviderContainer c) async {
    await c.read(apiClientProvider).get<Object?>(ApiEndpoints.coachPlanOverview, parser: (d) => d).catchError((_) => null);
    await pumpEventQueue();
  }

  test('the server ending the session signs the coach out, with a reason for the login screen', () async {
    await signIn(container);
    expect(container.read(authProvider).status, AuthStatus.authenticated);
    expect(container.read(activeGymIdProvider), isNotNull);

    await serverEndsTheSession(container);

    final auth = container.read(authProvider);
    expect(auth.status, AuthStatus.unauthenticated, reason: 'the router sends anyone unauthenticated to login');
    expect(auth.sessionEnded, isTrue);
    expect(await storage.getAccessToken(), isNull);
    expect(container.read(activeGymIdProvider), isNull);
  });

  test('a refused request while nobody is signed in leaves the login screen alone', () async {
    container.read(authProvider);
    await pumpEventQueue();
    expect(container.read(authProvider).status, AuthStatus.unauthenticated);

    await serverEndsTheSession(container);

    expect(container.read(authProvider).sessionEnded, isFalse);
  });

  test('signing out forgets the gym and what was kept for that account', () async {
    await signIn(container);
    container.read(recordedBalancesProvider.notifier).remember(kClientId, 3);

    await container.read(authProvider.notifier).logout();
    await pumpEventQueue();

    expect(container.read(authProvider).status, AuthStatus.unauthenticated);
    expect(container.read(authProvider).sessionEnded, isFalse, reason: 'the coach signed out on purpose');
    expect(container.read(activeGymIdProvider), isNull);
    expect(container.read(recordedBalancesProvider), isEmpty);
  });

  testWidgets('the login screen says the coach was signed out', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [authProvider.overrideWith((ref) => _SignedOutByServer(ref))],
      child: const MaterialApp(home: LoginScreen()),
    ));
    await tester.pump();

    expect(find.text('You were signed out. Please sign in again.'), findsOneWidget);
  });

  testWidgets('flags are forgotten on sign-out and read again on the next sign-in to the same gym', (tester) async {
    final flags = _CountingFlags();
    final c = ProviderContainer(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      telemetryServiceProvider.overrideWithValue(_noTelemetry(storage)),
      featureFlagServiceProvider.overrideWithValue(flags),
    ]);
    c.read(apiClientProvider).dio.httpClientAdapter = adapter;
    await tester.runAsync(() => signIn(c));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const TrainerFeatureFlagsSync(child: SizedBox()),
    ));
    await tester.pump();

    await tester.runAsync(() => c.read(authProvider.notifier).logout());
    await tester.pump();
    expect(flags.clears, 1);

    final before = flags.refreshes;
    await tester.runAsync(() => signIn(c));
    await tester.pump();
    expect(flags.refreshes, greaterThan(before), reason: 'not left on defaults until the 5-minute refresh');

    // Stops the controller's 5-minute refresh timer before the test ends.
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}

TelemetryService _noTelemetry(FakeSecureStorage storage) =>
    TelemetryService(appName: 'test', baseUrl: 'https://telemetry.invalid', storage: storage, enabled: false);

class _SignedOutByServer extends AuthNotifier {
  _SignedOutByServer(super.ref) {
    state = const AuthState(status: AuthStatus.unauthenticated, sessionEnded: true);
  }
}

class _CountingFlags implements FeatureFlagService {
  int refreshes = 0;
  int clears = 0;

  @override
  FeatureFlags get current => FeatureFlags.ptDefaults();

  @override
  Stream<FeatureFlags> get changes => const Stream.empty();

  @override
  Future<FeatureFlags> load() async => current;

  @override
  Future<FeatureFlags> refresh() async {
    refreshes++;
    return current;
  }

  @override
  Future<void> clear() async => clears++;

  @override
  void dispose() {}
}
