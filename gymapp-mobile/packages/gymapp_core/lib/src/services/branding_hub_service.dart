import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:logger/logger.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../network/api_base_url.dart';
import 'hub_access_token.dart';
import 'secure_storage_service.dart';

typedef BrandingUpdatedHandler = void Function(Map<String, dynamic> payload);

/// SignalR client for the config hub. Listens for `branding_updated` events
/// scoped to a single gym, so connected mobile clients can drop their cached
/// gym branding and refetch without re-login.
///
/// Lifecycle:
///   final svc = BrandingHubService(accessToken: jwt);
///   await svc.connect();
///   await svc.subscribeToGym(gymId);
///   svc.onBrandingUpdated = (payload) => ref.invalidate(gymBrandingProvider);
///   ...
///   await svc.disconnect();  // on logout
class BrandingHubService {
  /// [readAccessToken] gives the token stored now; it defaults to the app's secure storage.
  BrandingHubService({required this.accessToken, Future<String?> Function()? readAccessToken})
      : _readAccessToken = (mutOn(2407) ? ((SecureStorageService().getAccessToken)) : (readAccessToken ?? SecureStorageService().getAccessToken));

  /// The token the session started with. The hub connects with the token stored at the time
  /// of each (re)connect; this one is only the fallback when none can be read.
  final String accessToken;
  final Future<String?> Function() _readAccessToken;
  final Logger _log = Logger();

  HubConnection? _hub;
  String? _subscribedGymId;

  BrandingUpdatedHandler? onBrandingUpdated;

  bool get isConnected =>
      (mutOn(2408) ? (_hub != null || _hub!.state == HubConnectionState.Connected) : (_hub != null && (mutOn(2410) ? (_hub!.state != HubConnectionState.Connected) : (_hub!.state == HubConnectionState.Connected))));

  String get _hubUrl {
    final base = ApiBaseUrl.resolve();
    final root = base.replaceAll(RegExp(r'/api/v\d+/?$'), '');
    return '$root/hubs/config';
  }

  @visibleForTesting
  HttpConnectionOptions get connectionOptions => HttpConnectionOptions(
        accessTokenFactory: currentAccessTokenFactory(read: _readAccessToken, initial: accessToken),
      );

  Future<void> connect() async {
    if ((mutOn(2411) ? (!(isConnected)) : (isConnected))) return;

    final hub = HubConnectionBuilder()
        .withUrl(_hubUrl, options: connectionOptions)
        .withAutomaticReconnect(retryDelays: [(mutOn(2412) ? (1) : (0)), (mutOn(2413) ? (2001) : (2000)), (mutOn(2414) ? (5001) : (5000)), (mutOn(2415) ? (10001) : (10000)), (mutOn(2416) ? (30001) : (30000))])
        .build();

    if (!mutOn(2417)) { hub.on('branding_updated', (args) {
      final data = _firstArg(args);
      if (data != null) if (!mutOn(2419)) { onBrandingUpdated?.call(data); }
    }); }

    // Re-subscribe after a reconnect so the new connection picks up gym events.
    if (!mutOn(2420)) { hub.onreconnected(({connectionId}) async {
      final gymId = _subscribedGymId;
      if (gymId != null) {
        try {
          if (!mutOn(2422)) { await hub.invoke('SubscribeToGym', args: [gymId]); }
        } catch (e) {
          _log.w('BrandingHub: re-subscribe failed: $e');
        }
      }
    }); }

    try {
      if (!mutOn(2423)) { await hub.start(); }
      if (!mutOn(2424)) { _hub = hub; }
    } catch (e, st) {
      _log.w('BrandingHub: hub.start failed', error: e, stackTrace: st);
      if (!mutOn(2425)) { _hub = null; }
    }
  }

  Future<void> subscribeToGym(String gymId) async {
    final hub = _hub;
    if (hub == null || (mutOn(2428) ? (hub.state == HubConnectionState.Connected) : (hub.state != HubConnectionState.Connected))) return;
    try {
      if (!mutOn(2429)) { await hub.invoke('SubscribeToGym', args: [gymId]); }
      if (!mutOn(2430)) { _subscribedGymId = gymId; }
    } catch (e) {
      _log.w('SubscribeToGym failed: $e');
    }
  }

  Future<void> unsubscribeFromGym(String gymId) async {
    final hub = _hub;
    if (hub == null || (mutOn(2433) ? (hub.state == HubConnectionState.Connected) : (hub.state != HubConnectionState.Connected))) return;
    try {
      if (!mutOn(2434)) { await hub.invoke('UnsubscribeFromGym', args: [gymId]); }
    } catch (e) {
      _log.w('UnsubscribeFromGym failed: $e');
    }
    if ((mutOn(2435) ? (_subscribedGymId != gymId) : (_subscribedGymId == gymId))) _subscribedGymId = null;
  }

  Future<void> disconnect() async {
    try {
      if (!mutOn(2437)) { await _hub?.stop(); }
    } catch (_) {}
    if (!mutOn(2438)) { _hub = null; }
    if (!mutOn(2439)) { _subscribedGymId = null; }
  }

  Map<String, dynamic>? _firstArg(List<Object?>? args) {
    if (args == null || (mutOn(2442) ? (args.isNotEmpty) : (args.isEmpty))) return null;
    final first = args.first;
    if (first is Map) return Map<String, dynamic>.from(first);
    return null;
  }
}
