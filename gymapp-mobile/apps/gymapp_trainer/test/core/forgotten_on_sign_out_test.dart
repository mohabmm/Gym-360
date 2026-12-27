import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../integration/helpers/fake_secure_storage.dart';
import '../integration/helpers/signed_in_coach.dart';
import '../integration/helpers/test_api_client.dart';

/// Storage as slow as a real phone's: [gymRead] says when the saved gym is handed over.
class _SlowStorage extends FakeSecureStorage {
  final Completer<void> gymRead = Completer();
  _SlowStorage() : super({SecureStorageKey.currentGymId: 'old-gym'});

  @override
  Future<String?> read(SecureStorageKey key) async {
    final value = await super.read(key);
    if (key == SecureStorageKey.currentGymId) await gymRead.future;
    return value;
  }
}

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

void main() {
  // The next person on the phone kept getting this coach's notifications.
  test('signing out stops the notifications, while the server still knows who is asking', () async {
    late _Pushes pushes;
    final t = buildTestApiClient();
    final coach = await signedInCoach(t, overrides: [
      fcmServiceProvider.overrideWith((ref) => pushes = _Pushes(ref: ref, storage: t.storage)),
    ]);
    addTearDown(coach.dispose);
    final login = await t.storage.getAccessToken();

    await coach.read(authProvider.notifier).logout();

    expect(login, isNotNull);
    expect(pushes.loginWhenStopped, login);
    expect(pushes.nobody, greaterThan(0), reason: 'a sign-out with no network is made good later');
  });

  /// Test mode and the gym's colours stayed on after signing out, for the next coach on the phone.
  test('signing out turns off the gym\'s test mode and drops its branding', () async {
    final dir = await Directory.systemTemp.createTemp('sign_out');
    Hive.init(dir.path);
    addTearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });
    final settings = await Hive.openBox<dynamic>(StorageKeys.settingsBox);
    final gym = await Hive.openBox<dynamic>(StorageKeys.gymBox);
    await settings.put(StorageKeys.testMode, true);
    await gym.put(StorageKeys.gymBranding, {'primaryColor': '#FF0000'});
    final container = await signedInCoach(buildTestApiClient());
    addTearDown(container.dispose);
    expect(container.read(testModeProvider), isTrue);
    expect(container.read(gymBrandingProvider), isNot(same(GymBrandingTheme.defaultBranding)));

    await container.read(authProvider.notifier).logout();

    expect(container.read(testModeProvider), isFalse);
    expect(settings.get(StorageKeys.testMode), isNull);
    expect(container.read(gymBrandingProvider), same(GymBrandingTheme.defaultBranding));
  });

  /// The gym saved on the phone was read at start and could land after a sign-in, over the gym
  /// the coach had just signed in to.
  test('the gym read from the phone at start never replaces the one just signed in to', () async {
    final storage = _SlowStorage();
    final container = ProviderContainer(overrides: [secureStorageProvider.overrideWithValue(storage)]);
    addTearDown(container.dispose);

    final gym = container.read(activeGymIdProvider.notifier);
    await gym.setInitialGym('new-gym');
    storage.gymRead.complete();
    await pumpEventQueue();

    expect(container.read(activeGymIdProvider), 'new-gym');
  });
}
