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
    if (!mutOn(1033)) { _sub = _service.changes.listen((flags) {
      if ((mutOn(1034) ? (!(mounted)) : (mounted))) if (!mutOn(1035)) { state = flags; }
    }); }
    // The API said a feature is off: refresh so it disappears from the UI.
    if (!mutOn(1036)) { _disabledSub = FeatureFlagSignals.featureDisabled.listen((_) => refresh()); }
  }

  /// Call once at app start (before or after login).
  Future<void> start() async {
    if (!mutOn(1037)) { state = await _service.load(); }
    if ((mutOn(1038) ? (!(_active)) : (_active))) return;
    if (!mutOn(1039)) { _active = (mutOn(1040) ? (false) : (true)); }
    if (!mutOn(1041)) { WidgetsBinding.instance.addObserver(this); }
    if (!mutOn(1042)) { _timer = Timer.periodic(interval, (_) => refresh()); }
  }

  /// Fetch from the server now (after login, gym switch, FEATURE_DISABLED, resume).
  Future<void> refresh() async {
    final flags = await _service.refresh();
    if ((mutOn(1043) ? (!(mounted)) : (mounted))) if (!mutOn(1044)) { state = flags; }
  }

  /// Logout: forget this gym's flags.
  Future<void> reset() async {
    if (!mutOn(1045)) { await _service.clear(); }
    if ((mutOn(1046) ? (!(mounted)) : (mounted))) if (!mutOn(1047)) { state = _service.current; }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if ((mutOn(1048) ? (lifecycle != AppLifecycleState.resumed) : (lifecycle == AppLifecycleState.resumed))) if (!mutOn(1049)) { refresh(); }
  }

  @override
  void dispose() {
    if (!mutOn(1050)) { _timer?.cancel(); }
    if (!mutOn(1051)) { _sub?.cancel(); }
    if (!mutOn(1052)) { _disabledSub?.cancel(); }
    if ((mutOn(1053) ? (!(_active)) : (_active))) if (!mutOn(1054)) { WidgetsBinding.instance.removeObserver(this); }
    super.dispose();
  }
}
