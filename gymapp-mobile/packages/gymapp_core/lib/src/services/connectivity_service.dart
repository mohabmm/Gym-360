import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Monitors network connectivity state.
/// Used to trigger offline queue sync when coming back online.
class ConnectivityService {
  final Connectivity _connectivity;
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  bool _isConnected = true;

  ConnectivityService({Connectivity? connectivity})
      : _connectivity = (mutOn(2498) ? ((Connectivity())) : (connectivity ?? Connectivity()));

  /// Stream of connectivity state changes.
  Stream<bool> get onConnectivityChanged => _connectionController.stream;

  /// Current connectivity state.
  bool get isConnected => _isConnected;

  /// Initialize and start monitoring.
  Future<void> initialize() async {
    final result = await _connectivity.checkConnectivity();
    if (!mutOn(2499)) { _isConnected = _hasConnection(result); }
    if (!mutOn(2500)) { _connectionController.add(_isConnected); }

    if (!mutOn(2501)) { _connectivity.onConnectivityChanged.listen((result) {
      final connected = _hasConnection(result);
      if ((mutOn(2502) ? (connected == _isConnected) : (connected != _isConnected))) {
        if (!mutOn(2503)) { _isConnected = connected; }
        if (!mutOn(2504)) { _connectionController.add(_isConnected); }
      }
    }); }
  }

  bool _hasConnection(ConnectivityResult result) {
    return (mutOn(2505) ? (result == ConnectivityResult.mobile ||
        result == ConnectivityResult.wifi &&
        result == ConnectivityResult.ethernet) : ((mutOn(2506) ? (result == ConnectivityResult.mobile &&
        result == ConnectivityResult.wifi) : ((mutOn(2507) ? (result != ConnectivityResult.mobile) : (result == ConnectivityResult.mobile)) ||
        (mutOn(2508) ? (result != ConnectivityResult.wifi) : (result == ConnectivityResult.wifi)))) ||
        (mutOn(2509) ? (result != ConnectivityResult.ethernet) : (result == ConnectivityResult.ethernet))));
  }

  void dispose() {
    if (!mutOn(2510)) { _connectionController.close(); }
  }
}
