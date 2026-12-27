import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

const _boxes = [StorageKeys.userBox, StorageKeys.gymBox, StorageKeys.planFeaturesBox];

/// The push service as the app wires it, noting which topics the phone joins.
class _Pushes extends FCMService {
  final joined = <String>[];
  var started = 0;

  /// The login on the phone at the moment it was taken off the server's list.
  String? loginWhenStopped;

  final SecureStorageService storage;

  _Pushes({required super.ref, required this.storage}) : super(storage: storage);

  @override
  Future<void> initialize() async => started++;
  @override
  Future<void> unregister() async => loginWhenStopped = await storage.getAccessToken();

  var nobody = 0;
  @override
  Future<void> nobodySignedIn() async => nobody++;
  @override
  Future<void> subscribeToGlobal() async => joined.add('everyone');
  @override
  Future<void> subscribeToGym(String gymId) async => joined.add(gymId);
}

/// What the server answers to a right email and password. [gymId] null leaves only the memberships.
AuthResponse _answer({String role = 'Trainee', String? gymId = 'gym-1'}) => AuthResponse.fromJson({
      ...Samples.authResponse(),
      'user': {
        ...Samples.user(),
        'role': role,
        'gymId': gymId,
        'gymMemberships': [
          {'gymId': 'gym-7', 'gymName': 'First Gym'},
        ],
      },
    });

void main() {
  late Directory dir;
  late TestApiClient t;
  late ProviderContainer app;
  late _Pushes pushes;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('member_login');
    Hive.init(dir.path);
    for (final box in _boxes) {
      await Hive.openBox(box);
    }
    t = buildTestApiClient(session: TestSession.anonymous);
    await t.storage.clearAll();
    t.adapter.onGet(ApiEndpoints.profile,
        respond: (_) => t.adapter.ok({...Samples.user(), 'role': 'Trainee', 'memberNumber': '100245'}));
    app = ProviderContainer(overrides: [
      secureStorageProvider.overrideWithValue(t.storage),
      apiClientProvider.overrideWithValue(t.apiClient),
      fcmServiceProvider.overrideWith((ref) => pushes = _Pushes(ref: ref, storage: t.storage)),
    ]);
    await app.read(authProvider.future);
  });

  tearDown(() async {
    app.dispose();
    await Hive.close();
    await dir.delete(recursive: true);
  });

  AuthNotifier auth() => app.read(authProvider.notifier);
  AuthState state() => app.read(authProvider).requireValue;

  group('signing in', () {
    test('keeps the login and the gym on the phone and opens the app as that member', () async {
      await auth().login(_answer());

      expect(await t.storage.getAccessToken(), 'new-access-token');
      expect(await t.storage.getRefreshToken(), 'new-refresh-token');
      expect(await t.storage.read(SecureStorageKey.userId), 'user-1');
      expect(await t.storage.getCurrentGymId(), 'gym-1');
      expect((state().status, state().user?.id, state().currentGymId), (AuthStatus.authenticated, 'user-1', 'gym-1'));
    });

    test('takes the member number from the full profile: the login answer has none', () async {
      await auth().login(_answer());

      expect(state().user?.memberNumber, '100245');
      expect((Hive.box(StorageKeys.userBox).get(StorageKeys.cachedUser) as Map)['memberNumber'], '100245');
    });

    test('turns on pushes for this phone and for the member\'s gym', () async {
      await auth().login(_answer());

      expect(pushes.started, 1);
      expect(pushes.joined, ['everyone', 'gym-1']);
    });

    test('with no gym named directly, the gym of the membership is used', () async {
      await auth().login(_answer(gymId: null));

      expect(state().currentGymId, 'gym-7');
      expect(await t.storage.getCurrentGymId(), 'gym-7');
    });

    for (final role in ['Trainer', 'GymStaff', 'GymOwner']) {
      test('a $role account is refused, and nothing of it stays on the phone', () async {
        await expectLater(
          auth().login(_answer(role: role)),
          throwsA(isA<ApiException>().having((e) => e.errorCode, 'code', 'WRONG_APP_FOR_ROLE')),
        );

        expect(state().status, AuthStatus.unauthenticated);
        expect(await t.storage.getAccessToken(), isNull);
      });
    }
  });

  // The next person on the phone kept getting this member's notifications.
  test('signing out stops the notifications, while the server still knows who is asking', () async {
    await auth().login(_answer());

    await auth().logout();

    expect(pushes.loginWhenStopped, 'new-access-token');
    expect(pushes.nobody, 1, reason: 'the app opened with nobody signed in');
  });

  test('signing out leaves nothing of the member, the gym or its features on the phone', () async {
    await auth().login(_answer());
    await Hive.box(StorageKeys.gymBox).put(StorageKeys.gymBranding, {'primaryColor': '#fff'});
    await Hive.box(StorageKeys.planFeaturesBox).put(StorageKeys.cachedPlanFeatures, {'features': []});

    await auth().logout();

    expect((state().status, state().user, state().currentGymId), (AuthStatus.unauthenticated, null, null));
    expect(await t.storage.getAccessToken(), isNull);
    expect(await t.storage.getCurrentGymId(), isNull);
    for (final box in _boxes) {
      expect(Hive.box(box).isEmpty, isTrue, reason: box);
    }
  });

  test('a changed profile shows at once and is still there offline, with the same gym', () async {
    await auth().login(_answer());

    await auth().updateUser(state().user!.copyWith(firstName: 'منى'));

    expect((state().user?.firstName, state().currentGymId, state().status), ('منى', 'gym-1', AuthStatus.authenticated));
    expect((Hive.box(StorageKeys.userBox).get(StorageKeys.cachedUser) as Map)['firstName'], 'منى');
  });

  test('joining a gym keeps the member signed in and remembers the gym', () async {
    await auth().login(_answer());

    await auth().setActiveGym('gym-2');

    expect((state().status, state().user?.id, state().currentGymId), (AuthStatus.authenticated, 'user-1', 'gym-2'));
    expect(await t.storage.getCurrentGymId(), 'gym-2');
  });
}
