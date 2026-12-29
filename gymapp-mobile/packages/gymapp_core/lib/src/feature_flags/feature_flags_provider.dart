import 'dart:async';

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
    _sub = _service.changes.listen((flags) {
      if (mounted) state = flags;
    });
    // The API said a feature is off: refresh so it disappears from the UI.
    _disabledSub = FeatureFlagSignals.featureDisabled.listen((_) => _refreshAgain());
  }

  /// Every fetch is a new object. One that says what we already knew is no news: telling the app
  /// anyway rebuilt the navigation every [interval] and threw open pages, and what was being
  /// written on them, away.
  @override
  bool updateShouldNotify(FeatureFlags old, FeatureFlags current) => old != current;

  /// Call once at app start (before or after login).
  Future<void> start() async {
    state = await _service.load();
    if (_active) return;
    _active = true;
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(interval, (_) => _refreshAgain());
  }

  /// Fetch from the server now (after login or a gym switch, or at start with somebody signed in).
  Future<void> refresh() async {
    _signedIn = true;
    final flags = await _service.refresh();
    if (mounted) state = flags;
  }

  void _refreshAgain() {
    if (_signedIn) unawaited(refresh());
  }

  /// Logout: forget this gym's flags.
  Future<void> reset() async {
    _signedIn = false;
    await _service.clear();
    if (mounted) state = _service.current;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) _refreshAgain();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    _disabledSub?.cancel();
    if (_active) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
