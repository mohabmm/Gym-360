import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../integration/helpers/test_api_client.dart';

/// On the web the coach, member and staff apps share one site, so a saved login of
/// one role could be found by another app. The staff app must only reopen a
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

/// Notes the login still on the phone when its notifications are stopped.
class _Pushes extends FCMService {
  final SecureStorageService storage;
  String? loginWhenStopped;

  _Pushes({required super.ref, required this.storage}) : super(storage: storage);

  @override
  Future<void> unregister() async => loginWhenStopped = await storage.getAccessToken();

  var nobody = 0;
  @override
  Future<void> nobodySignedIn() async => nobody++;
}

Future<AuthState> _restore(ProviderContainer c) => c.read(authProvider.future);

void main() {
  late Directory dir;
  late TestApiClient t;
  late Box<dynamic> userBox;
  late _Pushes pushes;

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
      fcmServiceProvider.overrideWith((ref) => pushes = _Pushes(ref: ref, storage: t.storage)),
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

  test('a saved trainee login is dropped and asks for a sign-in', () async {
    final state = await restore(profileRole: 'trainee');

    expect(state.status, AuthStatus.unauthenticated);
    expect(state.dropped, (why: SavedLoginDrop.notStaffAccount, detail: 'role trainee'), reason: 'the login screen says why');
    expect(await t.storage.getAccessToken(), isNull);
    expect(await t.storage.getRefreshToken(), isNull);
    expect(userBox.get(StorageKeys.cachedUser), isNull);
  });

  test('a saved login the server no longer accepts is dropped, with the reason to show', () async {
    t.adapter.onGet(ApiEndpoints.profile, respond: (_) => t.adapter.error(401, code: 'UNAUTHORIZED'));
    t.adapter.onPost(ApiEndpoints.refreshToken, respond: (_) => t.adapter.error(401, code: 'INVALID_REFRESH_TOKEN'));

    final state = await _restore(container());

    expect(state.status, AuthStatus.unauthenticated);
    expect(state.dropped?.why, SavedLoginDrop.refusedByServer);
    expect(state.dropped?.detail, allOf(contains(ApiEndpoints.profile), contains('refresh 401')),
        reason: 'support can see which request ended the session and what the server said');
    expect(state.restoreFailure, isNull);
  });

  test('a desk with nothing saved gets no reason', () async {
    await t.storage.clearAll();

    final state = await _restore(container());

    expect(state.status, AuthStatus.unauthenticated);
    expect(state.dropped, isNull);
  });

  /// The login screen asks the server for things too (feature flags). With nobody signed in
  /// the server refuses, the session is reported as over and the sign-in state is read again.
  Future<AuthState> afterLoginScreenRefusal(ProviderContainer c) async {
    t.adapter.onGet(ApiEndpoints.featureFlagsMe, respond: (_) => t.adapter.error(401, code: 'UNAUTHORIZED'));
    await t.apiClient.get<Object?>(ApiEndpoints.featureFlagsMe, parser: (data) => data).catchError((_) => null);
    c.read(sessionInvalidatedProvider.notifier).state++;
    return c.read(authProvider.future);
  }

  test('a desk that never signed in is not told to sign in again when the login screen is refused', () async {
    await t.storage.clearAll();
    final c = container();
    await _restore(c);

    final state = await afterLoginScreenRefusal(c);

    expect(t.apiClient.lastSessionEnd, contains(ApiEndpoints.featureFlagsMe), reason: 'the refusal did happen');
    expect(state.status, AuthStatus.unauthenticated);
    expect(state.dropped, isNull);
  });

  test('the real reason stays on the login screen after a later refusal', () async {
    final c = container();
    t.adapter.onGet(ApiEndpoints.profile, respond: (_) => t.adapter.ok(_user('trainee')));
    final dropped = (await _restore(c)).dropped;
    expect(dropped?.why, SavedLoginDrop.notStaffAccount);

    final state = await afterLoginScreenRefusal(c);

    expect(state.dropped, dropped);
  });

  test('signing out on purpose leaves no reason, also after a later refusal', () async {
    await Hive.openBox<dynamic>(StorageKeys.gymBox);
    await Hive.openBox<dynamic>(StorageKeys.planFeaturesBox);
    final c = container();
    t.adapter.onGet(ApiEndpoints.profile, respond: (_) => t.adapter.ok(_user('GymStaff')));
    expect((await _restore(c)).status, AuthStatus.authenticated);
    await c.read(authProvider.notifier).logout();

    final state = await afterLoginScreenRefusal(c);

    expect(state.status, AuthStatus.unauthenticated);
    expect(state.dropped, isNull);
  });

  // The next person on the desk phone kept getting this person's notifications.
  test('signing out stops the notifications, while the server still knows who is asking', () async {
    await Hive.openBox<dynamic>(StorageKeys.gymBox);
    await Hive.openBox<dynamic>(StorageKeys.planFeaturesBox);
    final c = container();
    t.adapter.onGet(ApiEndpoints.profile, respond: (_) => t.adapter.ok(_user('GymStaff')));
    await _restore(c);
    final login = await t.storage.getAccessToken();

    await c.read(authProvider.notifier).logout();

    expect(login, isNotNull);
    expect(pushes.loginWhenStopped, login);
  });

  test('the desk app opened with nobody signed in drops what an offline sign-out left', () async {
    await t.storage.clearAll();

    expect((await _restore(container())).status, AuthStatus.unauthenticated);

    expect(pushes.nobody, 1);
  });

  // What the server really sends: /identity/profile names the role after its own enum
  // (GymStaff, GymOwner), not the short claim of the sign-in answer (staff, owner). The desk
  // was signed out at every start, on phones and on the web, because the two did not match.
  for (final (sent, claim) in [('GymStaff', 'staff'), ('GymOwner', 'owner'), ('gym_staff', 'staff')]) {
    test('a profile that names the role "$sent" reopens the desk as $claim', () async {
      final state = await restore(profileRole: sent);

      expect(state.status, AuthStatus.authenticated);
      expect(state.dropped, isNull);
      expect(state.user?.role, claim, reason: 'the same spelling as right after sign-in');
      expect(await t.storage.getAccessToken(), isNotNull, reason: 'the saved login is kept');
    });
  }

  test('a profile that names the role "Trainee" is still not let into the staff app', () async {
    final state = await restore(profileRole: 'Trainee');

    expect(state.status, AuthStatus.unauthenticated);
    expect(state.dropped?.why, SavedLoginDrop.notStaffAccount);
  });

  test('offline, a cached trainee profile does not sign in', () async {
    final state = await restore(cachedRole: 'trainee');
    expect(state.status, AuthStatus.unauthenticated);
  });

  test('offline, a cached staff profile still signs in', () async {
    final state = await restore(cachedRole: 'staff');
    expect(state.status, AuthStatus.authenticated);
    expect(state.user?.role, 'staff');
  });

  test('server unreachable and no kept profile: the saved login stays, with the reason to show', () async {
    final state = await restore();

    expect(state.status, AuthStatus.unauthenticated);
    expect(state.restoreFailure, isNotNull);
    expect(await t.storage.getRefreshToken(), isNotNull, reason: 'the next try can still open the account');
  });

  test('a good profile opens the desk even when it cannot be kept for later', () async {
    await userBox.close(); // Saving the profile now fails, as a full or blocked browser store would.

    final state = await restore(profileRole: 'staff');

    expect(state.status, AuthStatus.authenticated);
    expect(state.restoreFailure, isNull);
  });
}

