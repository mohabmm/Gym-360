import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/feature_flags.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/communication/presentation/providers/communication_providers.dart';
import 'package:gymapp_trainee/main.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:meta/meta.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import '../integration/helpers/fake_secure_storage.dart';
import 'gym_server.dart';

export 'gym_server.dart';

/// The phone's push service: the test sends what the server would.
class PhonePushes extends Fake implements FCMService {
  final _messages = StreamController<Map<String, dynamic>>.broadcast();
  Map<String, dynamic>? _pending;

  @override
  Stream<Map<String, dynamic>> get onMessage => _messages.stream;

  @override
  Map<String, dynamic>? takePendingTap() {
    final tap = _pending;
    _pending = null;
    return tap;
  }

  /// The member taps a notification that opens [route].
  void tap(String route) {
    _pending = {'_tapped': true, 'route': route};
    _messages.add(_pending!);
  }

  void arrive() => _messages.add({'type': 'session_recap'});

  @override
  Future<void> initialize() async {}
  @override
  Future<void> unregister() async {}
  @override
  Future<void> nobodySignedIn() async {}
  @override
  Future<void> subscribeToGlobal() async {}
  @override
  Future<void> subscribeToGym(String gymId) async {}
}

/// The phone's share sheet, keeping what the app handed to it.
class PhoneShareSheet extends SharePlatform {
  final shared = <ShareParams>[];

  @override
  Future<ShareResult> share(ShareParams params) async {
    shared.add(params);
    return const ShareResult('', ShareResultStatus.success);
  }
}

/// The live line of the chat: the test sends what the coach's side would.
class LiveChat extends Fake implements ChatRealtime {
  final _received = StreamController<Map<String, dynamic>>.broadcast();
  final _read = StreamController<Map<String, dynamic>>.broadcast();

  /// The conversations the app listens to now.
  final joined = <String>{};

  @override
  Stream<Map<String, dynamic>> get onMessageReceived => _received.stream;
  @override
  Stream<Map<String, dynamic>> get onMessagesRead => _read.stream;
  @override
  Future<void> joinConversation(String conversationId) async => joined.add(conversationId);
  @override
  Future<void> leaveConversation(String conversationId) async => joined.remove(conversationId);

  void messageIn(String conversationId) => _received.add({'conversationId': conversationId});
  void readIn(String conversationId) => _read.add({'conversationId': conversationId});
}

const _boxes = [
  StorageKeys.userBox,
  StorageKeys.gymBox,
  StorageKeys.planFeaturesBox,
  HiveFeatureFlagCache.boxName,
  StorageKeys.settingsBox,
  StorageKeys.exerciseCacheBox,
  StorageKeys.workoutCacheBox,
  StorageKeys.offlineQueueBox,
  StorageKeys.consentBox,
];

/// A test on the member's phone. The app is closed at the end, so nothing it keeps running (the
/// features are asked for again every few minutes) outlives the test.
@isTest
void memberTest(String description, Future<void> Function(WidgetTester tester, MemberApp app) body) {
  testWidgets(description, (tester) async {
    final app = MemberApp();
    try {
      await body(tester, app);
    } finally {
      await app._close(tester);
    }
  });
}

/// The member's phone with the whole app on it, as `main()` starts it: the real screens, router,
/// providers and API client. Only the server ([server]), the push service and the two live
/// connections are the test's.
class MemberApp {
  final GymServer server = GymServer();
  final PhonePushes pushes = PhonePushes();
  final LiveChat liveChat = LiveChat();
  final PhoneShareSheet shareSheet = PhoneShareSheet();
  /// Parts of the phone a test stands in for (the camera, the reader of a photo's text).
  final overrides = <Override>[];
  final FakeSecureStorage storage = FakeSecureStorage();
  ProviderContainer? _container;
  ProviderContainer get container => _container!;

  /// Call once at the top of `main()`: the phone's small stores start empty before every test.
  static void setUpPhone() {
    setUpAll(() => Future.wait([initializeDateFormatting('ar'), initializeDateFormatting('en')]));
    setUp(() async {
      for (final box in _boxes) {
        await Hive.openBox(box, bytes: Uint8List(0));
      }
    });
    tearDown(Hive.close);
  }

  /// Opens the app as Mona, signed in earlier on this phone, or with nobody [signedIn].
  Future<void> open(WidgetTester tester, {bool signedIn = true, String language = 'ar'}) async {
    if (signedIn) await _keepLogin();
    await Hive.box(StorageKeys.settingsBox).put(StorageKeys.locale, language);
    // Wide and tall: the test font is wider than a real one, and every row of a list is built.
    tester.view.physicalSize = const Size(600, 5000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _start(tester);
  }

  /// Closes the app and opens it again: only what the phone stored is still there.
  Future<void> restart(WidgetTester tester) async {
    await _close(tester);
    await _start(tester);
  }

  Future<void> _close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    _container?.dispose();
    await tester.pump(const Duration(seconds: 10));
  }

  Future<void> _keepLogin() async {
    await storage.write(SecureStorageKey.accessToken, 'jwt');
    await storage.write(SecureStorageKey.refreshToken, 'refresh');
    await storage.write(SecureStorageKey.currentGymId, 'gym-1');
  }

  Future<void> _start(WidgetTester tester) async {
    SharePlatform.instance = shareSheet;
    final container = _container = ProviderContainer(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      telemetryServiceProvider.overrideWithValue(
        TelemetryService(appName: 'test', baseUrl: 'https://test.local', storage: storage, enabled: false),
      ),
      fcmServiceProvider.overrideWithValue(pushes),
      featureFlagServiceProvider.overrideWith(createTraineeFeatureFlagService),
      brandingHubServiceProvider.overrideWithValue(null),
      chatRealtimeProvider.overrideWithValue(liveChat),
      ...overrides,
    ]);
    container.read(apiClientProvider).dio
      ..httpClientAdapter = server.http
      ..interceptors.removeWhere((i) => '${i.runtimeType}'.contains('Logging'));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const TraineeFeatureFlagsSync(child: GymAppTrainee()),
    ));
    await settle(tester);
  }

  /// Goes to [path] as a link or a menu row does.
  Future<void> go(WidgetTester tester, String path) async {
    container.read(routerProvider).go(path);
    await settle(tester);
  }

  /// The member puts the app away and comes back to it.
  Future<void> leaveAndComeBack(WidgetTester tester) async {
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
  }

  /// The language the app is in now.
  bool get isArabic => container.read(localeProvider).languageCode == 'ar';

  /// The address of the screen the member is on.
  String get at => container.read(routerProvider).routerDelegate.currentConfiguration.last.matchedLocation;

  /// Taps [target] and waits for the server's answers and what they change.
  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await settle(tester);
  }

  /// Lets the server's answers reach the screen: a request alone schedules no frame. Endless
  /// spinners must not hang the test, so it waits a fixed while instead of for stillness.
  static Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
}
