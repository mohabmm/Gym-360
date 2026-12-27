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
      : _connectivity = (mutOn(2513) ? ((Connectivity())) : (connectivity ?? Connectivity()));

  /// Stream of connectivity state changes.
  Stream<bool> get onConnectivityChanged => _connectionController.stream;

  /// Current connectivity state.
  bool get isConnected => _isConnected;

  /// Initialize and start monitoring.
  Future<void> initialize() async {
    final result = await _connectivity.checkConnectivity();
    if (!mutOn(2514)) { _isConnected = _hasConnection(result); }
    if (!mutOn(2515)) { _connectionController.add(_isConnected); }

    if (!mutOn(2516)) { _connectivity.onConnectivityChanged.listen((result) {
      final connected = _hasConnection(result);
      if ((mutOn(2517) ? (connected == _isConnected) : (connected != _isConnected))) {
        if (!mutOn(2518)) { _isConnected = connected; }
        if (!mutOn(2519)) { _connectionController.add(_isConnected); }
      }
    }); }
  }

  bool _hasConnection(ConnectivityResult result) {
    return (mutOn(2520) ? (result == ConnectivityResult.mobile ||
        result == ConnectivityResult.wifi &&
        result == ConnectivityResult.ethernet) : ((mutOn(2521) ? (result == ConnectivityResult.mobile &&
        result == ConnectivityResult.wifi) : ((mutOn(2522) ? (result != ConnectivityResult.mobile) : (result == ConnectivityResult.mobile)) ||
        (mutOn(2523) ? (result != ConnectivityResult.wifi) : (result == ConnectivityResult.wifi)))) ||
        (mutOn(2524) ? (result != ConnectivityResult.ethernet) : (result == ConnectivityResult.ethernet))));
  }

  void dispose() {
    if (!mutOn(2525)) { _connectionController.close(); }
  }
}
