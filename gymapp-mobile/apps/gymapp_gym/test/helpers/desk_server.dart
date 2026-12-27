import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';

import '../integration/helpers/test_api_client.dart';
import 'phone.dart';

/// Tall enough that no row of a desk screen is off the bottom.
const tallPhone = PhoneSetup(size: Size(390, 2600), textScale: 1);

/// An address of the API, as [ApiEndpoints] names it.
typedef ApiPath = String;

/// A desk screen that reads and writes through the app's real client, against a fake server:
/// what the test sees is what the API's own JSON turns into.
class DeskServer {
  final TestApiClient api = buildTestApiClient();

  /// What a screen needs besides the signed-in person and the server, e.g. the login screen.
  final List<Override> more = [];

  /// The device the screen is opened on.
  PhoneSetup device = tallPhone;

  void answersGet(ApiPath path, Object? data) => api.adapter.onGet(path, respond: (_) => api.adapter.ok(data));
  void accepts(ApiPath path) => api.adapter.onPost(path, respond: (_) => api.adapter.noContent());

  void refusesPost(ApiPath path, int status, String code) =>
      api.adapter.onPost(path, respond: (_) => api.adapter.error(status, code: code, message: 'in English'));

  void acceptsPut(ApiPath path) => api.adapter.onPut(path, respond: (_) => api.adapter.noContent());

  void refusesPut(ApiPath path, int status, String code) =>
      api.adapter.onPut(path, respond: (_) => api.adapter.error(status, code: code, message: 'in English'));

  void refusesGet(ApiPath path, int status, String code) =>
      api.adapter.onGet(path, respond: (_) => api.adapter.error(status, code: code, message: 'in English'));

  /// The body of the last write sent.
  Map<String, dynamic>? get lastSent => api.adapter.recorded.lastWhere((r) => r.method != 'GET').bodyAsMap;

  /// The writes sent so far, as "METHOD path".
  List<String> get writes => [for (final r in api.adapter.recorded) if (r.method != 'GET') '${r.method} ${r.path}'];

  List<String> get reads => [for (final r in api.adapter.recorded) if (r.method == 'GET') r.path];

  /// Opens [screen] signed in as [role].
  Future<void> open(
    WidgetTester tester,
    Widget screen, {
    String role = 'receptionist',
    Map<String, bool> flags = const {},
  }) =>
      pumpOnPhone(tester, screen, phone: device, overrides: [
        apiClientProvider.overrideWithValue(api.apiClient),
        secureStorageProvider.overrideWithValue(api.storage),
        authProvider.overrideWith(() => DeskAuth(role)),
        featureFlagServiceProvider.overrideWithValue(DeskFlags(flags)),
        ...more,
      ]);

  /// A state container on this server, for lists read without a screen.
  ProviderContainer container() {
    final state = ProviderContainer(overrides: [
      apiClientProvider.overrideWithValue(api.apiClient),
      currentGymIdProvider.overrideWithValue(kGymId),
    ]);
    addTearDown(state.dispose);
    return state;
  }
}
