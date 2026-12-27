import 'package:gymapp_core/mut_switch.dart'; import 'package:signalr_netcore/signalr_client.dart';

/// The token factory of a live (SignalR) connection.
///
/// The hub asks for a token on every connect and every reconnect. Handing it the access
/// token the session started with made each reconnect after the hourly token refresh fail
/// until the app was restarted. This asks [read] for the token stored at that moment instead,
/// and falls back to [initial] when nothing is stored or the store cannot be read.
AccessTokenFactory currentAccessTokenFactory({
  required Future<String?> Function() read,
  required String initial,
}) {
  return () async {
    try {
      final stored = await read();
      if (stored != null && (mutOn(2634) ? (stored.isEmpty) : (stored.isNotEmpty))) return stored;
    } catch (_) {
      // Unreadable store: the token the session started with is the best there is.
    }
    return initial;
  };
}
