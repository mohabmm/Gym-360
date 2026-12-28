import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/core/router.dart';

import '../integration/helpers/fake_secure_storage.dart';

/// Answers every refresh with a NEW FeatureFlags object, as the API-backed service does.
class _Flags implements FeatureFlagService {
  Map<String, bool> values = {for (final k in FeatureFlagKeys.ptModuleDefaults) k: true};

  FeatureFlags _fresh() => FeatureFlags(values: {...values}, preset: 'pt_module', origin: FeatureFlagsOrigin.server);

  @override
  FeatureFlags get current => _fresh();
  @override
  Stream<FeatureFlags> get changes => const Stream.empty();
  @override
  Future<FeatureFlags> load() async => _fresh();
  @override
  Future<FeatureFlags> refresh() async => _fresh();
  @override
  Future<void> clear() async {}
  @override
  void dispose() {}
}

class _Auth extends AuthNotifier {
  void signInAs(String role) =>
      state = AsyncData(AuthState(status: AuthStatus.authenticated, currentGymId: 'g-1', staffRole: role));

  @override
  Future<AuthState> build() async =>
      const AuthState(status: AuthStatus.authenticated, currentGymId: 'g-1', staffRole: 'receptionist');
}

/// Flags are fetched again every 5 minutes and on app resume. Each fetch built a new GoRouter,
/// which threw the receptionist out of a half-filled form back to the dashboard.
void main() {
  late _Flags flags;
  late ProviderContainer container;

  setUp(() async {
    flags = _Flags();
    container = ProviderContainer(overrides: [
      featureFlagServiceProvider.overrideWithValue(flags),
      authProvider.overrideWith(_Auth.new),
      telemetryServiceProvider.overrideWithValue(TelemetryService(
        appName: 'test',
        baseUrl: 'https://telemetry.invalid',
        storage: FakeSecureStorage(),
        enabled: false,
      )),
    ]);
    addTearDown(container.dispose);
    await container.read(authProvider.future);
  });

  test('the router survives a flags refresh that changed nothing', () async {
    final router = container.read(routerProvider);
    final before = container.read(featureFlagsProvider);

    await container.read(featureFlagsProvider.notifier).refresh();

    expect(identical(container.read(featureFlagsProvider), before), isFalse, reason: 'a refresh yields a new object');
    expect(identical(container.read(routerProvider), router), isTrue, reason: 'same router: the open form stays');
  });

  test('a real flag change keeps the router too (its redirect reads the new flags)', () async {
    final router = container.read(routerProvider);

    flags.values = {...flags.values, FeatureFlagKeys.ptPackageInterest: false};
    await container.read(featureFlagsProvider.notifier).refresh();

    expect(identical(container.read(routerProvider), router), isTrue);
    expect(container.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptPackageInterest), isFalse);
  });

  testWidgets('the login screen opens the home right after the sign-in without an error', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final router = container.read(routerProvider);

    // As the login screen does: the sign-in is stored and, in the same breath, the home is opened.
    (container.read(authProvider.notifier) as _Auth).signInAs('owner');
    final opened = await router.routeInformationParser.parseRouteInformationWithDependencies(
      RouteInformation(uri: Uri.parse(RoutePaths.dashboard), state: RouteInformationState<void>(type: NavigatingType.go)),
      context,
    );

    expect(opened.uri.toString(), RoutePaths.dashboard);
    await tester.pumpAndSettle();
  });
}
