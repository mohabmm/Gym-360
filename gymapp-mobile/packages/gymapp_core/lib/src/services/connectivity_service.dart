import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Monitors network connectivity state.
/// Used to trigger offline queue sync when coming back online.
class ConnectivityService {
  final Connectivity _connectivity;
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  StreamSubscription<ConnectivityResult>? _changes;
  bool _isConnected = true;

  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  /// Stream of connectivity state changes.
  Stream<bool> get onConnectivityChanged => _connectionController.stream;

  /// Current connectivity state.
  bool get isConnected => _isConnected;

  /// Initialize and start monitoring.
  Future<void> initialize() async {
    final result = await _connectivity.checkConnectivity();
    if (_connectionController.isClosed) return; // the screen closed meanwhile
    _isConnected = _hasConnection(result);
    _connectionController.add(_isConnected);

    _changes = _connectivity.onConnectivityChanged.listen((result) {
      final connected = _hasConnection(result);
      if (connected != _isConnected) {
        _isConnected = connected;
        _connectionController.add(_isConnected);
      }
    });
  }

  /// Everything but "none" may reach the server: a VPN or an iPhone's "other" network does too.
  bool _hasConnection(ConnectivityResult result) => result != ConnectivityResult.none;

  void dispose() {
    unawaited(_changes?.cancel());
    _connectionController.close();
  }
}
