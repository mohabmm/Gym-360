import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../integration/helpers/test_api_client.dart';

/// On the web the coach, member and staff apps share one site, so a saved login of
/// one role could be found by another app. The member app must only reopen a
/// login of its own role, on the web and on phones alike.
Map<String, dynamic> _user(String role) => {
      'id': 'user-1',
      'email': 'someone@test.local',
      'firstName': 'Sara',
      'lastName': 'Adel',
      'phone': '+201000000009',
      'role': role,
      'status': 'Active',
      'gymId': 'gym-1',
      'gymName': 'Test Gym',
    };

Future<AuthState> _restore(ProviderContainer c) => c.read(authProvider.future);

void main() {
  late Directory dir;
  late TestApiClient t;
  late Box<dynamic> userBox;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('auth_restore_role');
    Hive.init(dir.path);
    userBox = await Hive.openBox(StorageKeys.userBox);
    t = buildTestApiClient();
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  ProviderContainer container() {
    final c = ProviderContainer(overrides: [
      secureStorageProvider.overrideWithValue(t.storage),
      apiClientProvider.overrideWithValue(t.apiClient),
      // The app's own notification service needs services that only main() sets up.
      fcmServiceProvider.overrideWith((ref) => FCMService(ref: ref, storage: t.storage)),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  /// Reopens the saved login. With no [profileRole] the server can't be reached.
  Future<AuthState> restore({String? profileRole, String? cachedRole}) async {
    if (cachedRole != null) {
      await userBox.put(StorageKeys.cachedUser, _user(cachedRole));
    }
    t.adapter.onGet(
      ApiEndpoints.profile,
      respond: (_) => profileRole == null
          ? t.adapter.error(503, code: 'UNAVAILABLE')
          : t.adapter.ok(_user(profileRole)),
    );
    return _restore(container());
  }

  test('a saved trainer login is dropped and asks for a sign-in', () async {
    final state = await restore(profileRole: 'trainer');

    expect(state.status, AuthStatus.unauthenticated);
    expect(await t.storage.getAccessToken(), isNull);
    expect(await t.storage.getRefreshToken(), isNull);
    expect(userBox.get(StorageKeys.cachedUser), isNull);
  });

  test('offline, a cached trainer profile does not sign in', () async {
    final state = await restore(cachedRole: 'trainer');
    expect(state.status, AuthStatus.unauthenticated);
  });

  test('offline, a cached trainee profile still signs in', () async {
    final state = await restore(cachedRole: 'trainee');
    expect(state.status, AuthStatus.authenticated);
    expect(state.user?.role, 'trainee');
  });

  test('a member who opened the app once with a connection gets in later without one', () async {
    await restore(profileRole: 'Trainee');
    t = buildTestApiClient();

    final offline = await restore();

    expect(offline.status, AuthStatus.authenticated);
    expect((offline.user?.id, offline.currentGymId), ('user-1', 'gym-1'));
  });

  // The profile endpoint names roles the way the server's own list spells them
  // (Trainee, GymStaff), not in the lower case of the sign-in answer.
  test('the server profile spelling "Trainee" reopens the saved login', () async {
    final state = await restore(profileRole: 'Trainee');
    expect(state.status, AuthStatus.authenticated);
  });

  for (final foreign in ['Trainer', 'GymStaff', 'GymOwner']) {
    test('the server profile spelling "$foreign" is still refused', () async {
      final state = await restore(profileRole: foreign);
      expect(state.status, AuthStatus.unauthenticated);
      expect(await t.storage.getAccessToken(), isNull);
    });
  }
}
