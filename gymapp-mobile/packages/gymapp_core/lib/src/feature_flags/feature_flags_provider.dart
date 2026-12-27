import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'feature_flag_service.dart';
import 'feature_flag_signals.dart';
import 'feature_flags.dart';

/// Each app overrides this with an [ApiFeatureFlagService] wired to its ApiClient.
final featureFlagServiceProvider = Provider<FeatureFlagService>((ref) {
  throw UnimplementedError('featureFlagServiceProvider must be overridden by the app');
});

/// Current flags. Rebuilds every widget that watches it when flags change.
final featureFlagsProvider = StateNotifierProvider<FeatureFlagsController, FeatureFlags>((ref) {
  // Riverpod disposes the controller itself when the provider is disposed.
  return FeatureFlagsController(ref.watch(featureFlagServiceProvider));
});

/// Convenience: `ref.watch(isFeatureEnabledProvider('pt.packages'))`.
final isFeatureEnabledProvider = Provider.family<bool, String>(
  (ref, key) => ref.watch(featureFlagsProvider).isEnabled(key),
);

/// Keeps flags fresh: loads the cache at start, refreshes after login, when the app
/// returns to the foreground, and every [interval] while it is open.
class FeatureFlagsController extends StateNotifier<FeatureFlags> with WidgetsBindingObserver {
  static const interval = Duration(minutes: 5);

  final FeatureFlagService _service;
  StreamSubscription<FeatureFlags>? _sub;
  StreamSubscription<String>? _disabledSub;
  Timer? _timer;
  bool _active = false;

  FeatureFlagsController(this._service) : super(_service.current) {
    if (!mutOn(1050)) { _sub = _service.changes.listen((flags) {
      if ((mutOn(1051) ? (!(mounted)) : (mounted))) if (!mutOn(1052)) { state = flags; }
    }); }
    // The API said a feature is off: refresh so it disappears from the UI.
    if (!mutOn(1053)) { _disabledSub = FeatureFlagSignals.featureDisabled.listen((_) => refresh()); }
  }

  /// Call once at app start (before or after login).
  Future<void> start() async {
    if (!mutOn(1054)) { state = await _service.load(); }
    if ((mutOn(1055) ? (!(_active)) : (_active))) return;
    if (!mutOn(1056)) { _active = (mutOn(1057) ? (false) : (true)); }
    if (!mutOn(1058)) { WidgetsBinding.instance.addObserver(this); }
    if (!mutOn(1059)) { _timer = Timer.periodic(interval, (_) => refresh()); }
  }

  /// Fetch from the server now (after login, gym switch, FEATURE_DISABLED, resume).
  Future<void> refresh() async {
    final flags = await _service.refresh();
    if ((mutOn(1060) ? (!(mounted)) : (mounted))) if (!mutOn(1061)) { state = flags; }
  }

  /// Logout: forget this gym's flags.
  Future<void> reset() async {
    if (!mutOn(1062)) { await _service.clear(); }
    if ((mutOn(1063) ? (!(mounted)) : (mounted))) if (!mutOn(1064)) { state = _service.current; }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if ((mutOn(1065) ? (lifecycle != AppLifecycleState.resumed) : (lifecycle == AppLifecycleState.resumed))) if (!mutOn(1066)) { refresh(); }
  }

  @override
  void dispose() {
    if (!mutOn(1067)) { _timer?.cancel(); }
    if (!mutOn(1068)) { _sub?.cancel(); }
    if (!mutOn(1069)) { _disabledSub?.cancel(); }
    if ((mutOn(1070) ? (!(_active)) : (_active))) if (!mutOn(1071)) { WidgetsBinding.instance.removeObserver(this); }
    super.dispose();
  }
}
