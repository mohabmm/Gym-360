import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Firebase on a phone where notifications are allowed.
class _Messaging implements FirebaseMessaging {
  _Messaging({this.openedWith, this.token = 'fcm-token'});

  final RemoteMessage? openedWith;
  Object? token;
  final newTokens = StreamController<String>();
  final asked = <Symbol, Map<Symbol, dynamic>>{};

  @override
  Stream<String> get onTokenRefresh => newTokens.stream;

  @override
  Future<String?> getToken({String? serviceWorkerScriptPath, String? vapidKey}) async =>
      token is Exception ? throw token! : token as String?;

  @override
  Future<RemoteMessage?> getInitialMessage() async => openedWith;

  @override
  Future<void> deleteToken() async => throw Exception('no network');

  @override
  Future<void> subscribeToTopic(String topic) async => throw Exception('no network');

  @override
  dynamic noSuchMethod(Invocation invocation) {
    asked[invocation.memberName] = invocation.namedArguments;
    if (invocation.memberName == #requestPermission) return Future.value(_allowed);
    if (invocation.memberName == #setForegroundNotificationPresentationOptions) return Future<void>.value();
    throw UnimplementedError('${invocation.memberName}');
  }
}

const _allowed = NotificationSettings(
  alert: AppleNotificationSetting.enabled,
  announcement: AppleNotificationSetting.disabled,
  authorizationStatus: AuthorizationStatus.authorized,
  badge: AppleNotificationSetting.enabled,
  carPlay: AppleNotificationSetting.disabled,
  lockScreen: AppleNotificationSetting.enabled,
  notificationCenter: AppleNotificationSetting.enabled,
  showPreviews: AppleShowPreviewSetting.always,
  timeSensitive: AppleNotificationSetting.disabled,
  criticalAlert: AppleNotificationSetting.disabled,
  sound: AppleNotificationSetting.enabled,
  providesAppNotificationSettings: AppleNotificationSetting.disabled,
);

class _Storage extends SecureStorageService {
  final saved = <SecureStorageKey, String>{SecureStorageKey.fcmToken: 'saved'};

  @override
  Future<String?> read(SecureStorageKey key) async => saved[key];
  @override
  Future<void> write(SecureStorageKey key, String value) async => saved[key] = value;
}

/// The banner an Android phone draws while the app is open.
class _Banner extends ForegroundNotificationPresenter {
  final shown = <RemoteMessage>[];
  late void Function(Map<String, dynamic> data) tap;

  @override
  Future<void> initialize({required void Function(Map<String, dynamic> data) onTap}) async => tap = onTap;
  @override
  Future<void> show(RemoteMessage message) async => shown.add(message);
}

class _Telemetry extends TelemetryService {
  _Telemetry() : super(appName: 'test', baseUrl: 'http://localhost', storage: SecureStorageService());

  final steps = <String>[];

  @override
  void log(TelemetryLevel level, String message,
      {Object? error, StackTrace? stackTrace, Map<String, dynamic>? attributes}) {
    steps.add('${attributes?['push.step']}');
    expect(message, isNot(contains('fcm-token')), reason: 'the token never leaves the phone in a log');
  }
}

RemoteMessage _push(String type) => RemoteMessage(data: {'type': type, 'route': '/x'});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  debugDefaultTargetPlatformOverride = TargetPlatform.android;
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/firebase_messaging'), (_) async => null);

  late _Banner banner;
  late _Storage storage;
  late _Telemetry telemetry;
  late FCMService fcm;
  late List<Map<String, dynamic>> heard;
  var plansRead = 0;

  Future<void> startWith(_Messaging messaging) async {
    banner = _Banner();
    storage = _Storage();
    telemetry = _Telemetry();
    heard = [];
    plansRead = 0;
    final container = ProviderContainer(overrides: [
      planFeaturesProvider.overrideWith((ref) {
        plansRead++;
        return const PlanFeaturesModel(gymId: 'g1', planCode: 'pro', planName: 'Pro', memberLimit: 1, trainerLimit: 1, staffLimit: 1, features: []);
      }),
    ]);
    addTearDown(container.dispose);
    container.listen(planFeaturesProvider, (_, __) {});
    fcm = container.read(Provider<FCMService>((ref) => FCMService(
        ref: ref, storage: storage, messaging: messaging, presenter: banner, telemetry: telemetry)));
    addTearDown(fcm.dispose);
    fcm.onMessage.listen(heard.add);
    await fcm.initialize();
    await pumpEventQueue();
  }

  Future<void> arrives(RemoteMessage message) async {
    FirebaseMessagingPlatform.onMessage.add(message);
    await pumpEventQueue();
  }

  test('a push while the app is open shows a banner and reaches the open screens', () async {
    await startWith(_Messaging());
    await arrives(_push('session_logged'));

    expect(banner.shown.single.data['type'], 'session_logged');
    expect(heard, [{'type': 'session_logged', 'route': '/x'}]);
    expect(fcm.takePendingTap(), isNull, reason: 'nobody tapped it');
  });

  test('the quiet pushes act on the app and draw nothing', () async {
    await startWith(_Messaging());
    final suspended = <bool>[];
    var configRefreshes = 0;
    fcm.onGymSuspensionChanged.listen(suspended.add);
    fcm.onConfigRefresh.listen((_) => configRefreshes++);

    await arrives(_push('gym_suspended'));
    await arrives(_push('gym_reactivated'));
    expect(plansRead, 1);
    await arrives(_push('config_refresh'));

    expect(suspended, [true, false]);
    expect((configRefreshes, plansRead), (1, 2), reason: 'what the gym\'s plan has is read again');
    expect(banner.shown, isEmpty);
  });

  test('a tap opens its screen once, wherever it was tapped', () async {
    await startWith(_Messaging());

    FirebaseMessagingPlatform.onMessageOpenedApp.add(_push('chat_message'));
    await pumpEventQueue();
    expect(fcm.takePendingTap(), {'type': 'chat_message', 'route': '/x', '_tapped': true});
    expect(fcm.takePendingTap(), isNull);

    banner.tap({'route': '/from-banner'});
    await pumpEventQueue();
    expect(heard.last, {'route': '/from-banner', '_tapped': true});
  });

  test('a tap that opened the closed app waits for the first screen', () async {
    await startWith(_Messaging(openedWith: _push('session_logged')));

    expect(fcm.takePendingTap(), {'type': 'session_logged', 'route': '/x', '_tapped': true});
  });

  test('a closed service hears nothing more', () async {
    await startWith(_Messaging());
    fcm.dispose();
    await arrives(_push('session_logged'));

    expect(banner.shown, isEmpty);
  });

  test('signing in again does not double every push', () async {
    await startWith(_Messaging());
    await fcm.initialize();
    await arrives(_push('session_logged'));

    expect(banner.shown, hasLength(1));
  });

  test('a new token from Firebase is kept, but not once the person signed out', () async {
    final messaging = _Messaging();
    await startWith(messaging);
    messaging.newTokens.add('token-2');
    await pumpEventQueue();
    expect(storage.saved[SecureStorageKey.fcmToken], 'token-2');

    await fcm.nobodySignedIn();
    messaging.newTokens.add('token-3');
    await pumpEventQueue();
    expect(storage.saved[SecureStorageKey.fcmToken], 'token-2');
  });

  test('the phone is asked for a visible notification with a sound', () async {
    final messaging = _Messaging();
    await startWith(messaging);

    for (final ask in [#requestPermission, #setForegroundNotificationPresentationOptions]) {
      final how = messaging.asked[ask]!;
      expect((how[#alert], how[#badge], how[#sound]), (true, true, true));
    }
    expect(messaging.asked[#requestPermission]![#provisional], isFalse);
  });

  test('each step that fails is reported, and the app goes on', () async {
    await startWith(_Messaging(token: null));
    await fcm.subscribeToGym('g1');
    await fcm.unregister();
    expect(telemetry.steps, ['get_token', 'topic', 'unregister']);

    await startWith(_Messaging(token: Exception('SERVICE_NOT_AVAILABLE')));
    expect(telemetry.steps, ['get_token']);
  });
}
