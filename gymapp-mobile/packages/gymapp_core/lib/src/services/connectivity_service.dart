import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';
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
      : _connectivity = (mutOn(2451) ? ((Connectivity())) : (connectivity ?? Connectivity()));

  /// Stream of connectivity state changes.
  Stream<bool> get onConnectivityChanged => _connectionController.stream;

  /// Current connectivity state.
  bool get isConnected => _isConnected;

  /// Initialize and start monitoring.
  Future<void> initialize() async {
    final result = await _connectivity.checkConnectivity();
    if ((mutOn(2452) ? (!(_connectionController.isClosed)) : (_connectionController.isClosed))) return; // the screen closed meanwhile
    if (!mutOn(2453)) { _isConnected = _hasConnection(result); }
    if (!mutOn(2454)) { _connectionController.add(_isConnected); }

    if (!mutOn(2455)) { _changes = _connectivity.onConnectivityChanged.listen((result) {
      final connected = _hasConnection(result);
      if ((mutOn(2456) ? (connected == _isConnected) : (connected != _isConnected))) {
        if (!mutOn(2457)) { _isConnected = connected; }
        if (!mutOn(2458)) { _connectionController.add(_isConnected); }
      }
    }); }
  }

  /// Everything but "none" may reach the server: a VPN or an iPhone's "other" network does too.
  bool _hasConnection(ConnectivityResult result) => (mutOn(2459) ? (result == ConnectivityResult.none) : (result != ConnectivityResult.none));

  void dispose() {
    if (!mutOn(2460)) { unawaited(_changes?.cancel()); }
    if (!mutOn(2461)) { _connectionController.close(); }
  }
}
