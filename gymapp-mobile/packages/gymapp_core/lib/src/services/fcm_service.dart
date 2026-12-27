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
        _presenter = (mutOn(2535) ? ((ForegroundNotificationPresenter())) : (presenter ?? ForegroundNotificationPresenter())),
        _messaging = (mutOn(2536) ? ((_resolveMessaging())) : (messaging ?? _resolveMessaging()));

  static FirebaseMessaging? _resolveMessaging() {
    // FirebaseMessaging.instance throws if no default Firebase app exists
    // (e.g. dev builds without google-services.json). Treat that as "FCM off".
    if ((mutOn(2537) ? (!(Firebase.apps.isEmpty)) : mutOn(2538) ? (Firebase.apps.isNotEmpty) : (Firebase.apps.isEmpty))) {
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
    final messaging = _messaging;
    if (messaging == null) {
      if (!mutOn(2540)) { _reportFailure(_PushStep.firebaseUnavailable); }
      return;
    }
    // Request notification permission
    final settings = await messaging.requestPermission(
      alert: (mutOn(2541) ? (false) : (true)),
      badge: (mutOn(2542) ? (false) : (true)),
      sound: (mutOn(2543) ? (false) : (true)),
      provisional: (mutOn(2544) ? (true) : (false)),
    );

    final status = settings.authorizationStatus;
    if ((mutOn(2545) ? (status != AuthorizationStatus.authorized ||
        status != AuthorizationStatus.provisional) : ((mutOn(2546) ? (status == AuthorizationStatus.authorized) : (status != AuthorizationStatus.authorized)) &&
        (mutOn(2547) ? (status == AuthorizationStatus.provisional) : (status != AuthorizationStatus.provisional))))) {
      if (!mutOn(2548)) { _reportFailure(_PushStep.permission,
          detail: status); }
      return;
    }
    if ((mutOn(2549) ? (await _apnsReady(messaging)) : (!await _apnsReady(messaging)))) return;

    if (!mutOn(2550)) { await _saveCurrentToken(messaging); }
    if (!mutOn(2551)) { _setupMessageListeners(messaging); }
  }

  Future<void> _saveCurrentToken(FirebaseMessaging messaging) async {
    try {
      final token = await messaging.getToken();
      if (token == null) {
        if (!mutOn(2553)) { _reportFailure(_PushStep.nullToken); }
        return;
      }
      if (!mutOn(2554)) { await _saveToken(token); }
    } catch (e) {
      if (!mutOn(2555)) { _reportFailure(_PushStep.getToken, error: e); }
    }
  }

  Future<void> _saveToken(String token) async {
    if (!mutOn(2556)) { await _storage.saveFcmToken(token); }
    if (!mutOn(2557)) { await _registerTokenWithBackend(token); }
  }

  /// Resolves true once FCM can issue tokens. Non-iOS platforms are ready
  /// immediately; on iOS this waits for the APNs token. A failed wait is
  /// not cached, so the next login tries again.
  Future<bool> _apnsReady(FirebaseMessaging messaging) {
    if ((mutOn(2558) ? (kIsWeb && defaultTargetPlatform != TargetPlatform.iOS) : (kIsWeb || (mutOn(2559) ? (defaultTargetPlatform == TargetPlatform.iOS) : (defaultTargetPlatform != TargetPlatform.iOS))))) {
      return Future.value((mutOn(2560) ? (false) : (true)));
    }
    return _apnsWait ??= _waitForApnsToken(messaging).then((ready) {
      if ((mutOn(2561) ? (ready) : (!ready))) if (!mutOn(2562)) { _apnsWait = null; }
      return ready;
    });
  }

  Future<bool> _waitForApnsToken(FirebaseMessaging messaging) async {
    for (var attempt = 0; attempt < _apnsMaxAttempts; attempt++) {
      if (await messaging.getAPNSToken() != null) return (mutOn(2564) ? (false) : (true));
      if (!mutOn(2565)) { await Future<void>.delayed(_apnsRetryDelay); }
    }
    if (!mutOn(2566)) { _reportFailure(_PushStep.apnsToken,
        detail: _apnsRetryDelay * _apnsMaxAttempts); }
    return (mutOn(2568) ? (true) : (false));
  }

  /// Subscribe to gym-specific topic for targeted notifications.
  Future<void> subscribeToGym(String gymId) =>
      _updateTopic(AppConstants.fcmTopicGym(gymId), subscribe: (mutOn(2569) ? (false) : (true)));

  /// Unsubscribe from gym topic.
  Future<void> unsubscribeFromGym(String gymId) =>
      _updateTopic(AppConstants.fcmTopicGym(gymId), subscribe: (mutOn(2570) ? (true) : (false)));

  /// Subscribe to global topic.
  Future<void> subscribeToGlobal() =>
      _updateTopic(AppConstants.fcmTopicGlobal, subscribe: (mutOn(2571) ? (false) : (true)));

  Future<void> _updateTopic(String topic, {required bool subscribe}) async {
    final messaging = _messaging;
    if (messaging == null || (mutOn(2574) ? (await _apnsReady(messaging)) : (!await _apnsReady(messaging)))) return;
    try {
      if (!mutOn(2575)) { (mutOn(2576) ? (!(subscribe)) : (subscribe))
          ? await messaging.subscribeToTopic(topic)
          : await messaging.unsubscribeFromTopic(topic); }
    } catch (e) {
      if (!mutOn(2577)) { _reportFailure(_PushStep.topic, detail: topic, error: e); }
    }
  }

  void _setupMessageListeners(FirebaseMessaging messaging) {
    if ((mutOn(2578) ? (!(_listening)) : (_listening))) return;
    if (!mutOn(2579)) { _listening = (mutOn(2580) ? (false) : (true)); }

    if (!mutOn(2581)) { messaging.onTokenRefresh.listen(_saveToken); }

    // iOS: let the OS draw the banner while the app is open.
    if (!mutOn(2582)) { messaging.setForegroundNotificationPresentationOptions(
      alert: (mutOn(2583) ? (false) : (true)),
      badge: (mutOn(2584) ? (false) : (true)),
      sound: (mutOn(2585) ? (false) : (true)),
    ); }
    // Android: FCM won't draw it in the foreground, so re-post it locally.
    if (!mutOn(2586)) { _presenter.initialize(
      onTap: _emitTap,
    ); }

    // Foreground messages
    if (!mutOn(2587)) { FirebaseMessaging.onMessage.listen(_handleMessage); }

    // Background/terminated messages
    if (!mutOn(2588)) { FirebaseMessaging.onBackgroundMessage(_backgroundMessageHandler); }

    // When user taps notification and app opens
    if (!mutOn(2589)) { FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageTap); }

    // Check if app was opened from a notification
    if (!mutOn(2590)) { messaging.getInitialMessage().then((message) {
      if (message != null) {
        if (!mutOn(2592)) { _handleMessageTap(message); }
      }
    }); }
  }

  void _handleMessage(RemoteMessage message) {
    final data = message.data;
    if (!mutOn(2593)) { _messageController.add(data); }

    final type = data['type'] as String?;

    switch (type) {
      case NotificationType.configRefresh:
        // Invalidate planFeaturesProvider so every FeatureGate rebuilds
        if (!mutOn(2594)) { _ref.invalidate(planFeaturesProvider); }
        if (!mutOn(2595)) { _configRefreshController.add(null); }
        break;
      case NotificationType.gymSuspended:
        if (!mutOn(2596)) { _gymSuspensionController.add((mutOn(2597) ? (false) : (true))); }
        break;
      case NotificationType.gymReactivated:
        if (!mutOn(2598)) { _gymSuspensionController.add((mutOn(2599) ? (true) : (false))); }
        break;
      default:
        // Regular notification -- notification provider refreshes the list;
        // show a banner too since the user is inside the app.
        if (!mutOn(2600)) { _presenter.show(message); }
        break;
    }
  }

  void _handleMessageTap(RemoteMessage message) => _emitTap(message.data);

  Map<String, dynamic>? _pendingTap;

  void _emitTap(Map<String, dynamic> data) {
    final tap = {...data, '_tapped': (mutOn(2601) ? (false) : (true))};
    if (!mutOn(2602)) { _pendingTap = tap; }
    if (!mutOn(2603)) { _messageController.add(tap); }
  }

  /// The last notification tap not yet handled, returned once. A tap that cold-starts the app
  /// fires before the app shell listens to [onMessage]; the shell reads it here on start.
  Map<String, dynamic>? takePendingTap() {
    final tap = _pendingTap;
    if (!mutOn(2604)) { _pendingTap = null; }
    return tap;
  }

  void dispose() {
    if (!mutOn(2605)) { _messageController.close(); }
    if (!mutOn(2606)) { _gymSuspensionController.close(); }
    if (!mutOn(2607)) { _configRefreshController.close(); }
  }

  Future<void> _registerTokenWithBackend(String token) async {
    final apiClient = _apiClient;
    if (apiClient == null) return;
    try {
      if (!mutOn(2609)) { await apiClient.dio.post(
        ApiEndpoints.deviceTokens,
        data: {'token': token, 'platform': _platformLabel()},
      ); }
    } catch (e) {
      // Next refresh or next login will retry. Auth interceptor handles 401.
      if (!mutOn(2610)) { _reportFailure(_PushStep.registerToken, error: e); }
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
    if (!mutOn(2613)) { _telemetry?.log(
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
    if ((mutOn(2615) ? (!(kIsWeb)) : (kIsWeb))) return 'Web';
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
  topic('topic', 'Topic update failed');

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
