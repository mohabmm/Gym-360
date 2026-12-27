import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/settings/data/datasources/settings_remote_datasource.dart';

import 'helpers/sample_payloads.dart';
import 'helpers/test_api_client.dart';

/// Settings screen — PDPL consent, My Data export, Delete Account.
void main() {
  late TestApiClient t;
  late SettingsRemoteDataSource ds;

  setUp(() {
    t = buildTestApiClient();
    ds = SettingsRemoteDataSource(apiClient: t.apiClient);
  });

  test('GET /identity/consent returns the saved choices', () async {
    t.adapter.onGet(
      ApiEndpoints.consent,
      respond: (_) => t.adapter.ok([
        {
          'id': 'c-1',
          'userId': 'user-1',
          'consentType': 'Marketing',
          'isGranted': true,
          'consentedAt': '2026-12-01T10:00:00Z',
          'consentText': 'v1',
        },
      ]),
    );
    final consents = await ds.getConsents();
    expect(t.onlyRequest.method, 'GET');
    expect(consents.single.consentType, 'Marketing');
    expect(consents.single.isGranted, isTrue);
  });

  test('POST /identity/consent for PDPL toggles', () async {
    t.adapter.onPost(
      ApiEndpoints.consent,
      respond: (_) => t.adapter.noContent(),
    );
    await ds.updateConsent('Marketing', false, consentText: 'v2');
    expect(t.onlyRequest.bodyAsMap, {
      'consentType': 'Marketing',
      'isGranted': false,
      'consentText': 'v2',
    });
  });

  test('GET /identity/my-data — PDPL export', () async {
    t.adapter.onGet(
      ApiEndpoints.myData,
      respond: (_) => t.adapter.ok({
        'data': {'Identity': Samples.user()},
        'generatedAt': '2026-12-15T10:00:00Z',
      }),
    );
    final export = await ds.downloadMyData();
    expect(t.onlyRequest.method, 'GET');
    expect((export['data'] as Map).containsKey('Identity'), isTrue);
  });

  test('DELETE /identity/account — PDPL deletion', () async {
    t.adapter.onDelete(
      ApiEndpoints.deleteAccount,
      respond: (_) => t.adapter.noContent(),
    );
    await ds.deleteAccount();
    expect(t.onlyRequest.method, 'DELETE');
  });
}
