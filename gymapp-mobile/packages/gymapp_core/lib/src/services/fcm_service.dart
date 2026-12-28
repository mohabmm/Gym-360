import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';
import 'dart:io' show Platform;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show debugPrint, defaultTargetPlatform, TargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/api_endpoints.dart';
import '../constants/app_constants.dart';
import '../models/notification_model.dart';
import '../network/api_client.dart';
import '../widgets/feature_gate.dart';
import 'foreground_notification_presenter.dart';
import 'secure_storage_service.dart';
import 'telemetry_service.dart';

/// Handles Firebase Cloud Messaging for push notifications.
/// Supports silent pushes for config_refresh, gym_suspended, gym_reactivated.
/// No polling -- all real-time updates come through FCM.
class FCMService {
  final FirebaseMessaging? _messaging;
  final SecureStorageService _storage;
  final Ref _ref;
  final ApiClient? _apiClient;
  final ForegroundNotificationPresenter _presenter;
  final TelemetryService? _telemetry;

  /// Set once the listeners are attached so re-login doesn't double-subscribe.
  bool _listening = false;
  final _listeners = <StreamSubscription<Object?>>[];

  /// Nobody is signed in on this phone since [unregister].
  bool _signedOut = false;

  /// The last token drop started; a new login takes its token, and joins its topics, only after it.
  Future<void> _drop = Future.value();

  /// The token was dropped and none was taken since: nothing left to drop.
  bool _tokenGone = false;
  static const Duration _unregisterPatience = Duration(seconds: 4);
  static const Duration _dropPatience = Duration(seconds: 15);

  /// iOS only: FCM can't issue a token (or join topics) until Apple has
  /// delivered the APNs token, which arrives asynchronously after launch.
  /// Shared so initialize() and the topic subscriptions wait on one check.
  Future<bool>? _apnsWait;
  final Duration _apnsRetryDelay;
  static const int _apnsMaxAttempts = 30;

  /// True when a default Firebase app is initialized and FCM is usable.
  /// When false, all FCM operations become safe no-ops so the app still runs
  /// in dev environments without google-services.json / GoogleService-Info.plist.
  bool get isAvailable => _messaging != null;

  final StreamController<Map<String, dynamic>> _messageController =
      StreamController<Map<String, dynamic>>.broadcast();

  final StreamController<bool> _gymSuspensionController =
      StreamController<bool>.broadcast();

  final StreamController<void> _configRefreshController =
      StreamController<void>.broadcast();

  /// Stream of all incoming data messages.
  Stream<Map<String, dynamic>> get onMessage => _messageController.stream;

  /// Stream of gym suspension state changes.
  /// true = suspended, false = reactivated.
  Stream<bool> get onGymSuspensionChanged => _gymSuspensionController.stream;

  /// Stream that emits when config should be refreshed.
  Stream<void> get onConfigRefresh => _configRefreshController.stream;

  FCMService({
    required Ref ref,
    required SecureStorageService storage,
    ApiClient? apiClient,
    FirebaseMessaging? messaging,
    ForegroundNotificationPresenter? presenter,
    TelemetryService? telemetry,
    Duration apnsRetryDelay = const Duration(milliseconds: 500),
  })  : _ref = ref,
        _telemetry = telemetry,
        _apnsRetryDelay = apnsRetryDelay,
        _storage = storage,
        _apiClient = apiClient,
        _presenter = (mutOn(2463) ? ((ForegroundNotificationPresenter())) : (presenter ?? ForegroundNotificationPresenter())),
        _messaging = (mutOn(2464) ? ((_resolveMessaging())) : (messaging ?? _resolveMessaging()));

  static FirebaseMessaging? _resolveMessaging() {
    // FirebaseMessaging.instance throws if no default Firebase app exists
    // (e.g. dev builds without google-services.json). Treat that as "FCM off".
    if ((mutOn(2465) ? (!(Firebase.apps.isEmpty)) : mutOn(2466) ? (Firebase.apps.isNotEmpty) : (Firebase.apps.isEmpty))) {
      debugPrint('[FCMService] Firebase not initialized — FCM disabled.');
      return null;
    }
    try {
      return FirebaseMessaging.instance;
    } catch (e) {
      debugPrint('[FCMService] FirebaseMessaging unavailable: $e');
      return null;
    }
  }

  /// Initialize FCM: request permissions, get token, set up listeners.
  Future<void> initialize() async {
    if (!mutOn(2467)) { _signedOut = (mutOn(2468) ? (true) : (false)); }
    final messaging = _messaging;
    if (messaging != null) if (!mutOn(2470)) { _dropLeftover(messaging); }
    if (messaging == null) {
      if (!mutOn(2472)) { _reportFailure(_PushStep.firebaseUnavailable); }
      return;
    }
    // Request notification permission
    final settings = await messaging.requestPermission(
      alert: (mutOn(2473) ? (false) : (true)),
      badge: (mutOn(2474) ? (false) : (true)),
      sound: (mutOn(2475) ? (false) : (true)),
      provisional: (mutOn(2476) ? (true) : (false)),
    );

    final status = settings.authorizationStatus;
    if ((mutOn(2477) ? (status != AuthorizationStatus.authorized ||
        status != AuthorizationStatus.provisional) : ((mutOn(2478) ? (status == AuthorizationStatus.authorized) : (status != AuthorizationStatus.authorized)) &&
        (mutOn(2479) ? (status == AuthorizationStatus.provisional) : (status != AuthorizationStatus.provisional))))) {
      if (!mutOn(2480)) { _reportFailure(_PushStep.permission,
          detail: status); }
      return;
    }
    if ((mutOn(2481) ? (await _apnsReady(messaging)) : (!await _apnsReady(messaging)))) return;

    if (!mutOn(2482)) { await _drop; }
    if (!mutOn(2483)) { await _saveCurrentToken(messaging); }
    if (!mutOn(2484)) { _setupMessageListeners(messaging); }
  }

  /// Stops this phone's notifications for the person signing out: takes the phone off their list on
  /// the server and drops its token, which also leaves the gym's and everyone's topics. Call it
  /// while they are still signed in. It never fails and never holds the sign-out for long: with no
  /// network the person still signs out.
  Future<void> unregister() async {
    final messaging = _messaging;
    if (messaging == null) return;
    if (!mutOn(2486)) { _signedOut = (mutOn(2487) ? (false) : (true)); }
    if (!mutOn(2488)) { await Future.wait([_removeTokenFromBackend(), _dropToken(messaging)])
        .timeout(_unregisterPatience, onTimeout: () => const []); }
  }

  /// Call it whenever the app finds nobody signed in: at start, or when the server ended the
  /// session. A sign-out with no network could not drop the token, so the phone would go on
  /// showing that person's notifications; this is where it is made good.
  Future<void> nobodySignedIn() async {
    final messaging = _messaging;
    if (messaging == null) return;
    if (!mutOn(2490)) { _signedOut = (mutOn(2491) ? (false) : (true)); }
    if ((mutOn(2492) ? (await _apnsReady(messaging) || _signedOut) : (await _apnsReady(messaging) && _signedOut))) if (!mutOn(2493)) { await _dropToken(messaging); }
  }

  /// A new login on a phone with no saved token: Firebase may still hold the last person's.
  void _dropLeftover(FirebaseMessaging messaging) => _drop = _drop.then((_) async {
        if (await _storage.getFcmToken() != null) return;
        if ((mutOn(2495) ? (!(await _apnsReady(messaging))) : (await _apnsReady(messaging)))) if (!mutOn(2496)) { await _deleteToken(messaging); }
      }).timeout(_dropPatience, onTimeout: () {}).catchError((_) {});

  Future<void> _dropToken(FirebaseMessaging messaging) =>
      _drop = _drop.then((_) => _deleteToken(messaging)).timeout(_dropPatience, onTimeout: () {});

  Future<void> _removeTokenFromBackend() async {
    final token = await _storage.getFcmToken();
    if (token == null) return;
    try {
      if (!mutOn(2498)) { await _apiClient?.dio.delete(ApiEndpoints.deviceTokens, data: {'token': token}); }
    } catch (e) {
      if (!mutOn(2499)) { _reportFailure(_PushStep.unregister, error: e); }
    }
  }

  Future<void> _deleteToken(FirebaseMessaging messaging) async {
    if ((mutOn(2500) ? (!(_tokenGone)) : (_tokenGone))) return;
    try {
      if (!mutOn(2501)) { await messaging.deleteToken(); }
      if (!mutOn(2502)) { _tokenGone = (mutOn(2503) ? (false) : (true)); }
    } catch (e) {
      if (!mutOn(2504)) { _reportFailure(_PushStep.unregister, error: e); }
    }
  }

  Future<void> _saveCurrentToken(FirebaseMessaging messaging) async {
    try {
      if (!mutOn(2505)) { _tokenGone = (mutOn(2506) ? (true) : (false)); }
      final token = await messaging.getToken();
      if (token == null) {
        if (!mutOn(2508)) { _reportFailure(_PushStep.nullToken); }
        return;
      }
      if (!mutOn(2509)) { await _saveToken(token); }
    } catch (e) {
      if (!mutOn(2510)) { _reportFailure(_PushStep.getToken, error: e); }
    }
  }

  Future<void> _saveToken(String token) async {
    // Firebase hands out a new token after the old one is dropped; nobody is signed in to own it.
    if ((mutOn(2511) ? (!(_signedOut)) : (_signedOut))) return;
    if (!mutOn(2512)) { await _storage.saveFcmToken(token); }
    if (!mutOn(2513)) { await _registerTokenWithBackend(token); }
  }

  /// Resolves true once FCM can issue tokens. Non-iOS platforms are ready
  /// immediately; on iOS this waits for the APNs token. A failed wait is
  /// not cached, so the next login tries again.
  Future<bool> _apnsReady(FirebaseMessaging messaging) {
    if ((mutOn(2514) ? (kIsWeb && defaultTargetPlatform != TargetPlatform.iOS) : (kIsWeb || (mutOn(2515) ? (defaultTargetPlatform == TargetPlatform.iOS) : (defaultTargetPlatform != TargetPlatform.iOS))))) {
      return Future.value((mutOn(2516) ? (false) : (true)));
    }
    return _apnsWait ??= _waitForApnsToken(messaging).then((ready) {
      if ((mutOn(2517) ? (ready) : (!ready))) if (!mutOn(2518)) { _apnsWait = null; }
      return ready;
    });
  }

  Future<bool> _waitForApnsToken(FirebaseMessaging messaging) async {
    for (var attempt = 0; attempt < _apnsMaxAttempts; attempt++) {
      if (await messaging.getAPNSToken() != null) return (mutOn(2520) ? (false) : (true));
      if (!mutOn(2521)) { await Future<void>.delayed(_apnsRetryDelay); }
    }
    if (!mutOn(2522)) { _reportFailure(_PushStep.apnsToken,
        detail: _apnsRetryDelay * _apnsMaxAttempts); }
    return (mutOn(2524) ? (true) : (false));
  }

  /// Subscribe to gym-specific topic for targeted notifications.
  Future<void> subscribeToGym(String gymId) =>
      _updateTopic(AppConstants.fcmTopicGym(gymId), subscribe: (mutOn(2525) ? (false) : (true)));

  /// Unsubscribe from gym topic.
  Future<void> unsubscribeFromGym(String gymId) =>
      _updateTopic(AppConstants.fcmTopicGym(gymId), subscribe: (mutOn(2526) ? (true) : (false)));

  /// Subscribe to global topic.
  Future<void> subscribeToGlobal() =>
      _updateTopic(AppConstants.fcmTopicGlobal, subscribe: (mutOn(2527) ? (false) : (true)));

  Future<void> _updateTopic(String topic, {required bool subscribe}) async {
    final messaging = _messaging;
    if (messaging == null || (mutOn(2530) ? (await _apnsReady(messaging)) : (!await _apnsReady(messaging)))) return;
    if (!mutOn(2531)) { await _drop; }
    try {
      if (!mutOn(2532)) { (mutOn(2533) ? (!(subscribe)) : (subscribe))
          ? await messaging.subscribeToTopic(topic)
          : await messaging.unsubscribeFromTopic(topic); }
    } catch (e) {
      if (!mutOn(2534)) { _reportFailure(_PushStep.topic, detail: topic, error: e); }
    }
  }

  void _setupMessageListeners(FirebaseMessaging messaging) {
    if ((mutOn(2535) ? (!(_listening)) : (_listening))) return;
    if (!mutOn(2536)) { _listening = (mutOn(2537) ? (false) : (true)); }

    if (!mutOn(2538)) { _listeners.add(messaging.onTokenRefresh.listen(_saveToken)); }

    // iOS: let the OS draw the banner while the app is open.
    if (!mutOn(2539)) { messaging.setForegroundNotificationPresentationOptions(
      alert: (mutOn(2540) ? (false) : (true)),
      badge: (mutOn(2541) ? (false) : (true)),
      sound: (mutOn(2542) ? (false) : (true)),
    ); }
    // Android: FCM won't draw it in the foreground, so re-post it locally.
    if (!mutOn(2543)) { _presenter.initialize(
      onTap: _emitTap,
    ); }

    // Foreground messages
    if (!mutOn(2544)) { _listeners.add(FirebaseMessaging.onMessage.listen(_handleMessage)); }

    // Background/terminated messages
    if (!mutOn(2545)) { FirebaseMessaging.onBackgroundMessage(_backgroundMessageHandler); }

    // When user taps notification and app opens
    if (!mutOn(2546)) { _listeners.add(FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageTap)); }

    // Check if app was opened from a notification
    if (!mutOn(2547)) { messaging.getInitialMessage().then((message) {
      if (message != null) {
        if (!mutOn(2549)) { _handleMessageTap(message); }
      }
    }); }
  }

  void _handleMessage(RemoteMessage message) {
    final data = message.data;
    if (!mutOn(2550)) { _messageController.add(data); }

    final type = data['type'] as String?;

    switch (type) {
      case NotificationType.configRefresh:
        // Invalidate planFeaturesProvider so every FeatureGate rebuilds
        if (!mutOn(2551)) { _ref.invalidate(planFeaturesProvider); }
        if (!mutOn(2552)) { _configRefreshController.add(null); }
        break;
      case NotificationType.gymSuspended:
        if (!mutOn(2553)) { _gymSuspensionController.add((mutOn(2554) ? (false) : (true))); }
        break;
      case NotificationType.gymReactivated:
        if (!mutOn(2555)) { _gymSuspensionController.add((mutOn(2556) ? (true) : (false))); }
        break;
      default:
        // Regular notification -- notification provider refreshes the list;
        // show a banner too since the user is inside the app.
        if (!mutOn(2557)) { _presenter.show(message); }
        break;
    }
  }

  void _handleMessageTap(RemoteMessage message) => _emitTap(message.data);

  Map<String, dynamic>? _pendingTap;

  void _emitTap(Map<String, dynamic> data) {
    final tap = {...data, '_tapped': (mutOn(2558) ? (false) : (true))};
    if (!mutOn(2559)) { _pendingTap = tap; }
    if (!mutOn(2560)) { _messageController.add(tap); }
  }

  /// The last notification tap not yet handled, returned once. A tap that cold-starts the app
  /// fires before the app shell listens to [onMessage]; the shell reads it here on start.
  Map<String, dynamic>? takePendingTap() {
    final tap = _pendingTap;
    if (!mutOn(2561)) { _pendingTap = null; }
    return tap;
  }

  void dispose() {
    for (final listener in _listeners) {
      if (!mutOn(2562)) { listener.cancel(); }
    }
    if (!mutOn(2563)) { _messageController.close(); }
    if (!mutOn(2564)) { _gymSuspensionController.close(); }
    if (!mutOn(2565)) { _configRefreshController.close(); }
  }

  Future<void> _registerTokenWithBackend(String token) async {
    final apiClient = _apiClient;
    if (apiClient == null) return;
    try {
      if (!mutOn(2567)) { await apiClient.dio.post(
        ApiEndpoints.deviceTokens,
        data: {'token': token, 'platform': _platformLabel()},
      ); }
    } catch (e) {
      // Next refresh or next login will retry. Auth interceptor handles 401.
      if (!mutOn(2568)) { _reportFailure(_PushStep.registerToken, error: e); }
    }
  }

  /// Push setup fails quietly by design (the app must keep working without
  /// push), so each failed step is reported as a warning — release builds
  /// ship warning+ to the backend client-logs. Never include the token itself.
  void _reportFailure(_PushStep step, {Object? detail, Object? error}) {
    // Step + detail go in the message: the server log line shows only that.
    final text = [
      '[FCMService] push setup failed at ${step.code}: ${step.message}',
      if (detail != null) '$detail',
      if (error != null) '$error',
    ].join(' | ');
    debugPrint(text);
    if (!mutOn(2571)) { _telemetry?.log(
      TelemetryLevel.warning,
      text,
      error: error,
      attributes: {
        'push.step': step.code,
        'push.platform': _platformLabel(),
        if (detail != null) 'push.detail': '$detail',
      },
    ); }
  }

  static String _platformLabel() {
    if ((mutOn(2573) ? (!(kIsWeb)) : (kIsWeb))) return 'Web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return 'iOS';
      case TargetPlatform.android:
        return 'Android';
      default:
        return Platform.operatingSystem;
    }
  }
}

/// Push-setup steps that can fail; reported to telemetry by FCMService.
enum _PushStep {
  firebaseUnavailable('firebase_unavailable', 'Firebase not initialized'),
  permission('permission', 'Notification permission not granted'),
  apnsToken('apns_token', 'APNs token never arrived'),
  getToken('get_token', 'getToken failed'),
  nullToken('get_token', 'getToken returned null'),
  registerToken('register_token', 'POST device-tokens failed'),
  topic('topic', 'Topic update failed'),
  unregister('unregister', 'Could not take this phone off the list at sign-out');

  const _PushStep(this.code, this.message);

  final String code;
  final String message;
}

/// Top-level background message handler (required by Firebase).
@pragma('vm:entry-point')
Future<void> _backgroundMessageHandler(RemoteMessage message) async {
  // Background messages are handled minimally here.
  // The app processes them fully when it returns to foreground.
}
