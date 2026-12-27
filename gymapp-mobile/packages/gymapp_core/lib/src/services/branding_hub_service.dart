import 'package:gymapp_core/mut_switch.dart'; import 'package:signalr_netcore/signalr_client.dart';

import '../network/api_base_url.dart';
import 'hub_access_token.dart';
import 'live_hub.dart';
import 'secure_storage_service.dart';

/// SignalR client for the config hub. Listens for `branding_updated` events
/// scoped to a single gym, so connected mobile clients can drop their cached
/// gym branding and refetch without re-login.
///
/// Lifecycle:
///   final svc = BrandingHubService(accessToken: jwt);
///   svc.onBrandingUpdated = (payload) => ref.invalidate(gymBrandingProvider);
///   await svc.connect();
///   await svc.subscribeToGym(gymId);
///   ...
///   await svc.disconnect();  // on logout
class BrandingHubService {
  /// [accessToken] is the token the session started with. The hub connects with the token
  /// [readAccessToken] gives at the time of each (re)connect (the app's secure storage by
  /// default); [accessToken] is only the fallback when none can be read.
  BrandingHubService({
    required String accessToken,
    Future<String?> Function()? readAccessToken,
    String? baseUrl,
    KeepTrying retry = const KeepTrying(),
  }) {
    if (!mutOn(2390)) { _hub = LiveHub(
      apiBaseUrl: (mutOn(2391) ? ((ApiBaseUrl.resolve())) : (baseUrl ?? ApiBaseUrl.resolve())),
      path: '/hubs/config',
      options: HttpConnectionOptions(
        accessTokenFactory: currentAccessTokenFactory(
          read: (mutOn(2392) ? ((SecureStorageService().getAccessToken)) : (readAccessToken ?? SecureStorageService().getAccessToken)),
          initial: accessToken,
        ),
      ),
      onConnected: _subscribeAgain,
      retry: retry,
    )..on('branding_updated', () => onBrandingUpdated); }
  }

  late final LiveHub _hub;
  String? _gymId;

  HubEventHandler? onBrandingUpdated;

  Future<void> connect() => _hub.connect();

  Future<void> _subscribeAgain({required bool afterGap}) async {
    final gymId = _gymId;
    if (gymId != null) if (!mutOn(2394)) { await _hub.invoke('SubscribeToGym', gymId); }
  }

  /// Kept until [disconnect]: every later (re)connect subscribes again.
  Future<void> subscribeToGym(String gymId) {
    if (!mutOn(2395)) { _gymId = gymId; }
    return _hub.invoke('SubscribeToGym', gymId);
  }

  Future<void> disconnect() => _hub.close();
}
