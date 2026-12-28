import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// APNs token shows up only after [apnsAfter] polls (null = never).
class _FakeMessaging implements FirebaseMessaging {
  _FakeMessaging({this.apnsAfter, this.permission = _authorized});

  final int? apnsAfter;
  final NotificationSettings permission;
  int apnsPolls = 0;
  final List<String> subscribed = [];
  bool tokenRequested = false;

  /// What happened to the phone's token and topics, in order. Dropping stays pending while [offline].
  final steps = <String>[];
  bool get tokenDropped => steps.contains('dropped');
  bool offline = false;
  final newTokens = StreamController<String>();

  @override
  Stream<String> get onTokenRefresh => newTokens.stream;

  @override
  Future<void> deleteToken() async {
    if (offline) await Completer<void>().future;
    steps.add('dropped');
  }

  @override
  Future<String?> getAPNSToken() async {
    apnsPolls++;
    final after = apnsAfter;
    return after != null && apnsPolls > after ? 'apns' : null;
  }

  @override
  Future<void> subscribeToTopic(String topic) async {
    steps.add('joined $topic');
    subscribed.add(topic);
  }

  @override
  Future<String?> getToken({
    String? serviceWorkerScriptPath,
    String? vapidKey,
  }) async {
    tokenRequested = true;
    steps.add('token');
    return 'fcm-token';
  }

  /// requestPermission is routed here so the fake needn't mirror its
  /// eight-parameter signature.
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #requestPermission) {
      return Future.value(permission);
    }
    throw UnimplementedError('${invocation.memberName}');
  }
}

const _authorized = NotificationSettings(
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

/// Captures what FCMService reports instead of shipping it.
class _FakeTelemetry extends TelemetryService {
  _FakeTelemetry()
      : super(appName: 'test', baseUrl: 'http://localhost', storage: SecureStorageService());

  final List<String> warnings = [];
  final List<Map<String, dynamic>?> attributes = [];

  @override
  void log(
    TelemetryLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? attributes,
  }) {
    if (level == TelemetryLevel.warning) {
      warnings.add(message);
      this.attributes.add(attributes);
    }
  }
}

const _denied = NotificationSettings(
  alert: AppleNotificationSetting.disabled,
  announcement: AppleNotificationSetting.disabled,
  authorizationStatus: AuthorizationStatus.denied,
  badge: AppleNotificationSetting.disabled,
  carPlay: AppleNotificationSetting.disabled,
  lockScreen: AppleNotificationSetting.disabled,
  notificationCenter: AppleNotificationSetting.disabled,
  showPreviews: AppleShowPreviewSetting.never,
  timeSensitive: AppleNotificationSetting.disabled,
  criticalAlert: AppleNotificationSetting.disabled,
  sound: AppleNotificationSetting.disabled,
  providesAppNotificationSettings: AppleNotificationSetting.disabled,
);

class _Storage extends SecureStorageService {
  final saved = <SecureStorageKey, String>{SecureStorageKey.fcmToken: 'this-phone', SecureStorageKey.accessToken: 'login'};

  @override
  Future<String?> read(SecureStorageKey key) async => saved[key];
  @override
  Future<void> write(SecureStorageKey key, String value) async => saved[key] = value;
}

/// The server, noting what it was asked.
class _Server implements HttpClientAdapter {
  final asked = <(String, String, Object?)>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancelled) async {
    asked.add((options.method, options.path, options.data));
    return ResponseBody.fromString('', 204);
  }

  @override
  void close({bool force = false}) {}
}

// The phone kept showing the last person's sessions and payments after they signed out.
void _signOutTests() {
  late _FakeMessaging messaging;
  late _Server server;
  late _Storage storage;
  late FCMService fcm;

  setUp(() {
    messaging = _FakeMessaging();
    server = _Server();
    storage = _Storage();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    fcm = container.read(Provider<FCMService>((ref) => FCMService(
          ref: ref,
          storage: storage,
          messaging: messaging,
          apiClient: ApiClient(baseUrl: 'https://api.test', storage: storage, enableLogging: false)..dio.httpClientAdapter = server,
        )));
  });

  Future<void> signOut() async {
    await fcm.unregister();
    storage.saved.clear();
  }

  test('takes this phone off the person\'s list and drops its token', () async {
    await fcm.unregister();

    final (method, path, body) = server.asked.single;
    expect((method, path), ('DELETE', ApiEndpoints.deviceTokens));
    expect(body, {'token': 'this-phone'});
    expect(messaging.tokenDropped, isTrue);
  });

  testWidgets('with no network the person still gets signed out', (tester) async {
    messaging.offline = true;
    var signedOut = false;

    fcm.unregister().then((_) => signedOut = true);
    await tester.pump(const Duration(seconds: 5));

    expect(signedOut, isTrue);
    await tester.pump(const Duration(seconds: 15));
  });

  // Signed out with no network: the token could not be dropped, so the phone kept showing that
  // person's payments and sessions for good.
  test('the next start with nobody signed in drops what an offline sign-out left', () async {
    await fcm.nobodySignedIn();
    await fcm.nobodySignedIn();

    expect(messaging.steps, ['dropped']);
  });

  test('the next person gets a new token, and joins their gym only after the old one is gone', () async {
    storage.saved.remove(SecureStorageKey.fcmToken);

    await Future.wait([_start(fcm), fcm.subscribeToGym('g2')]);

    expect(messaging.steps.first, 'dropped');
    expect(messaging.steps, containsAll(['token', 'joined gym_g2']));
    expect(storage.saved[SecureStorageKey.fcmToken], 'fcm-token');
  });

  // A desk phone changes hands all day: each person gets their own notifications, and only while signed in.
  test('two people one after the other: each is registered, and each is taken off again', () async {
    await _start(fcm);
    await signOut();
    await _start(fcm);
    await signOut();
    expect([for (final (method, _, _) in server.asked) method], ['POST', 'DELETE', 'POST', 'DELETE']);
    expect(messaging.steps, ['token', 'dropped', 'token', 'dropped']);

    await fcm.nobodySignedIn();
    expect(messaging.steps, hasLength(4), reason: 'nothing is left to drop');
  });

  test('someone still signed in keeps their token when the app opens again', () async {
    await _start(fcm);

    expect(messaging.tokenDropped, isFalse);
    expect(server.asked.single.$1, 'POST');
  });
}

/// Starts notifications; the message listeners after the token need a real phone.
Future<void> _start(FCMService fcm) => fcm.initialize().catchError((_) {});

FCMService _service(_FakeMessaging messaging, {TelemetryService? telemetry}) {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  final provider = Provider<FCMService>(
    (ref) => FCMService(
      ref: ref,
      storage: SecureStorageService(),
      messaging: messaging,
      telemetry: telemetry,
      apnsRetryDelay: Duration.zero,
    ),
  );
  return container.read(provider);
}

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('signing out', _signOutTests);

  group('iOS APNs readiness', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);

    test('waits for the APNs token before joining a topic', () async {
      final messaging = _FakeMessaging(apnsAfter: 3);

      await _service(messaging).subscribeToGlobal();

      expect(messaging.apnsPolls, 4);
      expect(messaging.subscribed, ['global']);
    });

    test('gym and global subscriptions share one APNs wait', () async {
      final messaging = _FakeMessaging(apnsAfter: 2);
      final fcm = _service(messaging);

      await Future.wait([fcm.subscribeToGlobal(), fcm.subscribeToGym('g1')]);

      expect(messaging.apnsPolls, 3);
      expect(messaging.subscribed, unorderedEquals(['global', 'gym_g1']));
    });

    test('gives up quietly when APNs never delivers a token', () async {
      final messaging = _FakeMessaging();
      final fcm = _service(messaging);

      await fcm.initialize();
      await fcm.subscribeToGlobal();

      expect(messaging.tokenRequested, isFalse);
      expect(messaging.subscribed, isEmpty);
    });

    test('reports a denied permission to telemetry', () async {
      final telemetry = _FakeTelemetry();
      final messaging = _FakeMessaging(apnsAfter: 0, permission: _denied);

      await _service(messaging, telemetry: telemetry).initialize();

      expect(messaging.tokenRequested, isFalse);
      expect(telemetry.warnings.single, contains('permission'));
      expect(telemetry.warnings.single, contains('denied'));
      expect(telemetry.attributes.single?['push.step'], 'permission');
    });

    test('reports a missing APNs token to telemetry', () async {
      final telemetry = _FakeTelemetry();

      await _service(_FakeMessaging(), telemetry: telemetry).initialize();

      expect(telemetry.warnings.single, contains('apns_token'));
      expect(telemetry.attributes.single?['push.platform'], 'iOS');
    });

    test('retries the wait on the next call after a failed one', () async {
      final messaging = _FakeMessaging(apnsAfter: 30);
      final fcm = _service(messaging);

      await fcm.subscribeToGlobal();
      expect(messaging.subscribed, isEmpty);

      await fcm.subscribeToGlobal();
      expect(messaging.subscribed, ['global']);
    });
  });

  test('Android does not wait for APNs', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final messaging = _FakeMessaging();

    await _service(messaging).subscribeToGym('g1');

    expect(messaging.apnsPolls, 0);
    expect(messaging.subscribed, ['gym_g1']);
  });
}
