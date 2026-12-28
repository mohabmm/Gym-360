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

/// Keeps flags fresh: loads the cache at start, refreshes after login, and from then until the
/// logout when the app returns to the foreground and every [interval] while it is open.
class FeatureFlagsController extends StateNotifier<FeatureFlags> with WidgetsBindingObserver {
  static const interval = Duration(minutes: 5);

  final FeatureFlagService _service;
  StreamSubscription<FeatureFlags>? _sub;
  StreamSubscription<String>? _disabledSub;
  Timer? _timer;
  bool _active = false;

  /// Somebody is signed in: the app asked for their flags and has not signed them out since. With
  /// nobody in, the server refuses the question and the app took that for a session it ended.
  bool _signedIn = false;

  FeatureFlagsController(this._service) : super(_service.current) {
    if (!mutOn(1050)) { _sub = _service.changes.listen((flags) {
      if ((mutOn(1051) ? (!(mounted)) : (mounted))) if (!mutOn(1052)) { state = flags; }
    }); }
    // The API said a feature is off: refresh so it disappears from the UI.
    if (!mutOn(1053)) { _disabledSub = FeatureFlagSignals.featureDisabled.listen((_) => _refreshAgain()); }
  }

  /// Call once at app start (before or after login).
  Future<void> start() async {
    if (!mutOn(1054)) { state = await _service.load(); }
    if ((mutOn(1055) ? (!(_active)) : (_active))) return;
    if (!mutOn(1056)) { _active = (mutOn(1057) ? (false) : (true)); }
    if (!mutOn(1058)) { WidgetsBinding.instance.addObserver(this); }
    if (!mutOn(1059)) { _timer = Timer.periodic(interval, (_) => _refreshAgain()); }
  }

  /// Fetch from the server now (after login or a gym switch, or at start with somebody signed in).
  Future<void> refresh() async {
    if (!mutOn(1060)) { _signedIn = (mutOn(1061) ? (false) : (true)); }
    final flags = await _service.refresh();
    if ((mutOn(1062) ? (!(mounted)) : (mounted))) if (!mutOn(1063)) { state = flags; }
  }

  void _refreshAgain() {
    if ((mutOn(1064) ? (!(_signedIn)) : (_signedIn))) if (!mutOn(1065)) { unawaited(refresh()); }
  }

  /// Logout: forget this gym's flags.
  Future<void> reset() async {
    if (!mutOn(1066)) { _signedIn = (mutOn(1067) ? (true) : (false)); }
    if (!mutOn(1068)) { await _service.clear(); }
    if ((mutOn(1069) ? (!(mounted)) : (mounted))) if (!mutOn(1070)) { state = _service.current; }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if ((mutOn(1071) ? (lifecycle != AppLifecycleState.resumed) : (lifecycle == AppLifecycleState.resumed))) if (!mutOn(1072)) { _refreshAgain(); }
  }

  @override
  void dispose() {
    if (!mutOn(1073)) { _timer?.cancel(); }
    if (!mutOn(1074)) { _sub?.cancel(); }
    if (!mutOn(1075)) { _disabledSub?.cancel(); }
    if ((mutOn(1076) ? (!(_active)) : (_active))) if (!mutOn(1077)) { WidgetsBinding.instance.removeObserver(this); }
    super.dispose();
  }
}
