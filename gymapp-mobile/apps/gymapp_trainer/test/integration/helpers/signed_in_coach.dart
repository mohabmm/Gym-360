import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';

import 'sample_payloads.dart';
import 'test_api_client.dart';

/// A container whose coach signed in for real through [t] (login endpoint, saved tokens, active
/// gym), for screens that read the signed-in coach. In a widget test, call it in `runAsync`.
Future<ProviderContainer> signedInCoach(TestApiClient t, {List<Override> overrides = const []}) async {
  await t.storage.clearAll();
  t.adapter.onPost(ApiEndpoints.login, respond: (_) => t.adapter.ok(Samples.authResponse()));
  final container = ProviderContainer(overrides: [
    secureStorageProvider.overrideWithValue(t.storage),
    apiClientProvider.overrideWithValue(t.apiClient),
    telemetryServiceProvider.overrideWithValue(
        TelemetryService(appName: 'test', baseUrl: 'https://telemetry.invalid', storage: t.storage, enabled: false)),
    ...overrides,
  ]);
  await container.read(authProvider.notifier).login('coach@test.local', 'p@ss1234');
  return container;
}
