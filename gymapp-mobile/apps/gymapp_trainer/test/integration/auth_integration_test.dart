import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';

import 'helpers/fake_secure_storage.dart';
import 'helpers/sample_payloads.dart';
import 'helpers/test_api_client.dart';

/// Signing in and registering through the app's own sign-in code. (These tests used to send the
/// requests themselves: nobody checked that the login is kept, or that only coaches get in.)
late TestApiClient t;
late ProviderContainer app;

FakeSecureStorage get _phone => t.storage;

void _serverAnswersLogin({String role = 'Trainer', String? gymId = 'gym-1', List<Object>? memberships}) {
  final user = {...Samples.trainerUser(), 'role': role, 'gymId': gymId};
  if (memberships != null) user['gymMemberships'] = memberships;
  t.adapter.onPost(ApiEndpoints.login, respond: (_) => t.adapter.ok({...Samples.authResponse(), 'user': user}));
}

Future<void> _signIn() => app.read(authProvider.notifier).login('coach@test.local', 'p@ss1234');

void main() {
  setUp(() async {
    t = buildTestApiClient(session: TestSession.anonymous);
    await t.storage.clearAll();
    app = ProviderContainer(overrides: [
      secureStorageProvider.overrideWithValue(t.storage),
      apiClientProvider.overrideWithValue(t.apiClient),
      telemetryServiceProvider.overrideWithValue(
          TelemetryService(appName: 'test', baseUrl: 'https://telemetry.invalid', storage: t.storage, enabled: false)),
    ]);
    addTearDown(app.dispose);
  });
  _loginTests();
  _registerTests();
  _reopenTests();
}

void _loginTests() {
  test('a coach who signs in is in, stays signed in on this phone, and works in their gym', () async {
    _serverAnswersLogin();

    await _signIn();
    await pumpEventQueue();

    final sent = t.requestWhere(method: 'POST', path: '/api/v1/identity/login');
    expect(sent.bodyAsMap, {'email': 'coach@test.local', 'password': 'p@ss1234'});
    expect(sent.header('authorization'), anyOf(isNull, isEmpty));
    expect(app.read(authProvider).status, AuthStatus.authenticated);
    expect(await _phone.getAccessToken(), 'new-access-token');
    expect(await _phone.getRefreshToken(), 'new-refresh-token');
    expect(await _phone.getUserId(), 'trainer-1');
    expect(app.read(activeGymIdProvider), 'gym-1');
    expect(await _phone.getCurrentGymId(), isNotNull, reason: 'the next start opens the same gym');
  });

  for (final (role, code) in const [('Trainee', 'ROLE_TRAINEE_NOT_ALLOWED'), ('GymOwner', 'ROLE_NOT_ALLOWED')]) {
    test('a $role is told this app is for coaches, and nothing of their login stays on the phone', () async {
      _serverAnswersLogin(role: role);

      await expectLater(_signIn(), throwsA(isA<ApiException>().having((e) => e.errorCode, 'code', code)));

      expect(app.read(authProvider).status, AuthStatus.unauthenticated);
      expect(await _phone.getAccessToken(), isNull);
      expect(await _phone.getUserId(), isNull);
    });
  }

  test('a wrong password signs nobody in', () async {
    t.adapter.onPost(ApiEndpoints.login, respond: (_) => t.adapter.error(401, code: 'INVALID_CREDENTIALS'));

    await expectLater(_signIn(), throwsA(isA<UnauthorizedException>()));

    expect(app.read(authProvider).status, AuthStatus.unauthenticated);
    expect(await _phone.getAccessToken(), isNull);
  });

  test("when the server names no gym, the first gym of the coach's memberships is used", () async {
    _serverAnswersLogin(gymId: '', memberships: [
      {'id': 'm1', 'gymId': 'gym-7', 'gymName': 'First', 'membershipType': 'TrainerStaff', 'status': 'Active'},
      {'id': 'm2', 'gymId': 'gym-8', 'gymName': 'Second', 'membershipType': 'TrainerStaff', 'status': 'Active'},
    ]);

    await _signIn();

    expect(app.read(activeGymIdProvider), 'gym-7');
  });
}

void _registerTests() {
  const request = RegisterRequest(
    email: 'new-coach@test.local',
    password: 'Strong#123',
    firstName: 'Omar',
    lastName: 'Hassan',
    phone: '+201000000001',
    role: 'GymOwner',
    dataProcessingConsent: true,
    marketingConsent: false,
  );

  test('registering in the coach app always asks for a coach account, with the consents as given', () async {
    t.adapter.onPost(ApiEndpoints.register, respond: (_) => t.adapter.ok(Samples.authResponse()));

    await app.read(authProvider.notifier).register(request);

    final body = t.requestWhere(method: 'POST', path: '/api/v1/identity/register').bodyAsMap!;
    expect(body['role'], 'Trainer');
    expect((body['dataProcessingConsent'], body['marketingConsent']), (true, false));
    expect((body['firstName'], body['lastName'], body['phone']), ('Omar', 'Hassan', '+201000000001'));
    expect(await _phone.getAccessToken(), 'new-access-token');
  });

  test('a refused registration names each field that is wrong, and signs nobody in', () async {
    Map<String, Object> wrong(String field, String message) =>
        {'code': 'VALIDATION_ERROR', 'message': message, 'meta': {'field': field}};
    t.adapter.onPost(ApiEndpoints.register,
        respond: (_) => t.adapter.rawResponse(400, {
              'data': null,
              'message': 'Validation failed',
              'errors': [wrong('Email', 'Email is already taken'), wrong('Password', 'Password must be 8+ chars')],
            }));

    await expectLater(
      app.read(authProvider.notifier).register(request),
      throwsA(isA<ValidationException>().having((e) => e.fieldErrors, 'fields', {
        'Email': 'Email is already taken',
        'Password': 'Password must be 8+ chars',
      })),
    );

    expect(app.read(authProvider).status, isNot(AuthStatus.authenticated));
    expect(await _phone.getAccessToken(), isNull);
  });
}

void _reopenTests() {
  for (final (status, expected) in const [('Active', AuthStatus.authenticated), ('pending', AuthStatus.pending)]) {
    test('opening the app again asks the server who the coach is: $status', () async {
      _serverAnswersLogin();
      t.adapter.onGet(ApiEndpoints.profile, respond: (_) => t.adapter.ok({...Samples.trainerUser(), 'status': status}));
      await _signIn();

      await app.read(authProvider.notifier).refreshProfile();

      final asked = t.requestWhere(method: 'GET', path: '/api/v1/identity/profile');
      expect((asked.header('authorization'), asked.header('x-gym-id')), ('Bearer new-access-token', kGymId));
      expect(asked.header('accept-language'), 'ar', reason: 'the server answers in the language of the app');
      expect(app.read(authProvider).status, expected);
    });
  }
}
