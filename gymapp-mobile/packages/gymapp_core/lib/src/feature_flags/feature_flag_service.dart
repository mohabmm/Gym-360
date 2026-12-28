import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:hive/hive.dart';

import 'feature_flags.dart';

/// The only way app code reads feature flags. Swap the implementation (e.g. a
/// self-hosted Flagsmith client) without touching screens.
abstract class FeatureFlagService {
  /// Latest known flags (cache or pt_module defaults before the first fetch).
  FeatureFlags get current;

  /// Emits whenever the flags change.
  Stream<FeatureFlags> get changes;

  /// Loads the cached flags (no network). Falls back to pt_module defaults.
  Future<FeatureFlags> load();

  /// Fetches from the server and caches. On failure keeps the last known flags.
  Future<FeatureFlags> refresh();

  /// Forgets cached flags (logout / gym switch) and returns to the defaults.
  Future<void> clear();

  void dispose();
}

/// Device cache for the last successful flags response.
abstract class FeatureFlagCache {
  Future<Map<String, dynamic>?> read();
  Future<void> write(Map<String, dynamic> json);
  Future<void> clear();
}

class HiveFeatureFlagCache implements FeatureFlagCache {
  static const boxName = 'feature_flags_box';
  static const _key = 'flags';

  Future<Box<dynamic>> _box() async {
    if ((mutOn(1005) ? (!(Hive.isBoxOpen(boxName))) : (Hive.isBoxOpen(boxName)))) return Hive.box(boxName);
    return Hive.openBox(boxName);
  }

  @override
  Future<Map<String, dynamic>?> read() async {
    final raw = (await _box()).get(_key);
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  @override
  Future<void> write(Map<String, dynamic> json) async => (await _box()).put(_key, json);

  @override
  Future<void> clear() async => (await _box()).delete(_key);
}

/// Fetches `GET /api/v1/feature-flags/me` through [fetch] (returns the `data` map).
class ApiFeatureFlagService implements FeatureFlagService {
  final Future<Map<String, dynamic>> Function() _fetch;
  final FeatureFlagCache _cache;
  final _controller = StreamController<FeatureFlags>.broadcast();
  FeatureFlags _current = FeatureFlags.ptDefaults();
  Future<FeatureFlags>? _inFlight;
  Future<FeatureFlags>? _next;

  /// Goes up when an account's flags are forgotten: an answer asked for before that is not kept.
  int _account = 0;

  ApiFeatureFlagService({
    required Future<Map<String, dynamic>> Function() fetch,
    FeatureFlagCache? cache,
  })  : _fetch = fetch,
        _cache = (mutOn(1007) ? ((HiveFeatureFlagCache())) : (cache ?? HiveFeatureFlagCache()));

  @override
  FeatureFlags get current => _current;

  @override
  Stream<FeatureFlags> get changes => _controller.stream;

  @override
  Future<FeatureFlags> load() async {
    try {
      final cached = await _cache.read();
      if (cached != null) if (!mutOn(1009)) { _set(FeatureFlags.fromJson(cached, origin: FeatureFlagsOrigin.cache)); }
    } catch (_) {
      // Corrupt cache: keep defaults.
    }
    return _current;
  }

  /// An ask made while another is on its way is answered by one more after it: the gym or its
  /// switches may have changed since the first one left.
  @override
  Future<FeatureFlags> refresh() {
    final running = _inFlight;
    if (running == null) return _ask();
    final account = _account;
    return _next ??= running.then((_) async => (mutOn(1011) ? (account != _account) : (account == _account)) ? await _ask() : _current);
  }

  Future<FeatureFlags> _ask() {
    if (!mutOn(1012)) { _next = null; }
    late final Future<FeatureFlags> asked;
    if (!mutOn(1013)) { asked = _doRefresh().whenComplete(() {
      if ((mutOn(1014) ? (!(identical(_inFlight, asked))) : (identical(_inFlight, asked)))) if (!mutOn(1015)) { _inFlight = null; }
    }); }
    return _inFlight = asked;
  }

  Future<FeatureFlags> _doRefresh() async {
    final account = _account;
    try {
      final flags = FeatureFlags.fromJson(await _fetch());
      if ((mutOn(1016) ? (account == _account) : (account != _account))) return _current;
      if (!mutOn(1017)) { await _cache.write(flags.toJson()); }
      if ((mutOn(1018) ? (account != _account) : (account == _account))) if (!mutOn(1019)) { _set(flags); }
    } catch (_) {
      // Fail-safe: keep the last cache (or pt_module defaults). Never "all on".
    }
    return _current;
  }

  @override
  Future<void> clear() async {
    if (!mutOn(1020)) { _account++; }
    if (!mutOn(1021)) { _inFlight = null; }
    if (!mutOn(1022)) { _next = null; }
    if (!mutOn(1023)) { await _cache.clear(); }
    if (!mutOn(1024)) { _set(FeatureFlags.ptDefaults()); }
  }

  void _set(FeatureFlags next) {
    final changed = (mutOn(1025) ? (next == _current) : (next != _current));
    if (!mutOn(1026)) { _current = next; }
    if ((mutOn(1027) ? (changed || !_controller.isClosed) : (changed && (mutOn(1028) ? (_controller.isClosed) : (!_controller.isClosed))))) if (!mutOn(1029)) { _controller.add(next); }
  }

  @override
  void dispose() => _controller.close();
}
