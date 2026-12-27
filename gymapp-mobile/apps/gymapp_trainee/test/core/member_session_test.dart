import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/last_data.dart';
import 'package:gymapp_trainee/core/member_data.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';
import 'package:gymapp_trainee/features/workouts/presentation/providers/workouts_providers.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../exercise_progress_fixtures.dart';
import '../integration/helpers/fake_secure_storage.dart';
import '../integration/helpers/mock_http_adapter.dart';
import '../integration/helpers/sample_payloads.dart';

/// Whoever is signed in, changed by the test.
class _Auth extends AuthNotifier {
  @override
  Future<AuthState> build() async => _signedIn('member-a');

  void become(String? userId) =>
      state = AsyncData(userId == null ? const AuthState(status: AuthStatus.unauthenticated) : _signedIn(userId));

  static AuthState _signedIn(String id) => AuthState(
        status: AuthStatus.authenticated,
        user: UserModel.fromJson({...Samples.user(), 'id': id}),
        currentGymId: 'gym-1',
      );
}

void main() {
  group('the server ends the session while the app is open', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('member_session');
      Hive.init(dir.path);
      await Hive.openBox(StorageKeys.userBox);
    });

    tearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });

    test('the member is signed out and sent to login instead of staying on screens full of errors', () async {
      final storage = FakeSecureStorage({
        SecureStorageKey.accessToken: 'old-jwt',
        SecureStorageKey.refreshToken: 'old-refresh',
        SecureStorageKey.currentGymId: 'gym-1',
      });
      final container = ProviderContainer(overrides: [
        secureStorageProvider.overrideWithValue(storage),
        telemetryServiceProvider.overrideWithValue(
          TelemetryService(appName: 'test', baseUrl: 'https://test.local', storage: storage, enabled: false),
        ),
        fcmServiceProvider.overrideWith((ref) => FCMService(ref: ref, storage: storage)),
      ]);
      addTearDown(container.dispose);
      // The app's own client (with its session-ended hook), answering from the test.
      final api = container.read(apiClientProvider);
      final adapter = MockHttpAdapter();
      api.dio.httpClientAdapter = adapter;
      adapter.onGet(ApiEndpoints.profile, respond: (_) => adapter.ok({...Samples.user(), 'role': 'Trainee'}));
      adapter.onGet(ApiEndpoints.myPlan, respond: (_) => adapter.error(401, code: 'UNAUTHORIZED'));
      adapter.onPost(ApiEndpoints.refreshToken, respond: (_) => adapter.error(401, code: 'INVALID_REFRESH_TOKEN'));
      container.listen(authProvider, (_, __) {});
      expect((await container.read(authProvider.future)).status, AuthStatus.authenticated);

      await expectLater(api.get(ApiEndpoints.myPlan, parser: (data) => data), throwsA(isA<ApiException>()));

      final signedOut = await container.read(authProvider.future);
      expect(signedOut.status, AuthStatus.unauthenticated);
      expect(signedOut.sessionEnded, isTrue, reason: 'the login screen tells the member they were signed out');
    });

    test('opening the app with no saved login is not "you were signed out"', () async {
      final container = ProviderContainer(overrides: [
        secureStorageProvider.overrideWithValue(FakeSecureStorage({})),
        fcmServiceProvider.overrideWith((ref) => FCMService(ref: ref, storage: FakeSecureStorage({}))),
      ]);
      addTearDown(container.dispose);

      final state = await container.read(authProvider.future);

      expect(state.status, AuthStatus.unauthenticated);
      expect(state.sessionEnded, isFalse);
    });
  });

  // The coach's board does not depend on who is signed in, so it used to stay in memory.
  for (final (what, next) in const [('another member signs in', 'member-b'), ('the member signs out', null)]) {
    test('when $what, the previous member\'s data is dropped', () async {
      var loads = 0;
      final container = ProviderContainer(overrides: [
        authProvider.overrideWith(_Auth.new),
        myExerciseProgressProvider.overrideWith((ref) async {
          loads++;
          return trialBoard();
        }),
      ]);
      addTearDown(container.dispose);
      container.listen(memberDataResetProvider, (_, __) {});
      container.listen(myExerciseProgressProvider, (_, __) {});
      await container.read(authProvider.future);
      await container.read(myExerciseProgressProvider.future);
      expect(loads, 1);

      (container.read(authProvider.notifier) as _Auth).become(next);
      await container.read(myExerciseProgressProvider.future);

      expect(loads, 2);
    });
  }

  // None of these depends on who is signed in, so the next member could be shown them.
  final notTiedToAMember = <String, ProviderOrFamily>{
    "the coach's exercise board": myExerciseProgressProvider,
    'the trial recap': myTrialRecapProvider,
    'the payments': paymentHistoryProvider,
    'the workouts': workoutsProvider,
    'the workout history': workoutLogsProvider,
  };
  for (final MapEntry(key: what, value: provider) in notTiedToAMember.entries) {
    test('$what of one member is not kept for the next', () {
      expect(memberScopedProviders, contains(provider));
    });
  }

  // A provider remembers its last value through a reload, so a failed one may only keep showing
  // it while everything in memory was loaded for the member who is signed in now.
  for (final (who, next, kept) in const [('the same member', 'member-a', true), ('another member', 'member-b', false)]) {
    test('after signing out, $who signing in ${kept ? 'still keeps' : 'no longer keeps'} the last data on a failed reload', () async {
      final container = ProviderContainer(overrides: [authProvider.overrideWith(_Auth.new)]);
      addTearDown(container.dispose);
      container.listen(memberDataResetProvider, (_, __) {});
      await container.read(authProvider.future);
      final auth = container.read(authProvider.notifier) as _Auth;

      auth.become(null);
      auth.become(next);

      expect(container.read(keepLastDataProvider), kept);
    });
  }
}
