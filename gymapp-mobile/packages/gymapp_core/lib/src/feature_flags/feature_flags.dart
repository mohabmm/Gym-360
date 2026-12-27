import 'package:gymapp_core/mut_switch.dart'; import 'feature_flag_keys.dart';

/// Where the current flag values came from.
enum FeatureFlagsOrigin {
  /// Fresh from `GET /feature-flags/me`.
  server,

  /// Last successful response, read from the device cache.
  cache,

  /// Never fetched and no cache: the pt_module defaults.
  defaults,
}

/// Immutable snapshot of the resolved flags for the signed-in user's gym.
class FeatureFlags {
  final Map<String, bool> values;
  final String preset;
  final FeatureFlagsOrigin origin;
  final DateTime? fetchedAt;

  const FeatureFlags({
    required this.values,
    required this.preset,
    required this.origin,
    this.fetchedAt,
  });

  /// Fail-safe fallback: pt_module, never "all on".
  factory FeatureFlags.ptDefaults() => FeatureFlags(
        values: {for (final k in FeatureFlagKeys.ptModuleDefaults) k: (mutOn(1013) ? (false) : (true))},
        preset: 'pt_module',
        origin: FeatureFlagsOrigin.defaults,
      );

  /// Unknown keys are OFF.
  bool isEnabled(String key) => (mutOn(1014) ? ((false)) : (values[key] ?? (mutOn(1015) ? (true) : (false))));

  bool allEnabled(Iterable<String> keys) => (mutOn(1016) ? (keys.any(isEnabled)) : (keys.every(isEnabled)));

  FeatureFlags withOrigin(FeatureFlagsOrigin next) =>
      FeatureFlags(values: values, preset: preset, origin: next, fetchedAt: fetchedAt);

  /// Parses the `data` object of `GET /api/v1/feature-flags/me`.
  factory FeatureFlags.fromJson(Map<String, dynamic> json, {FeatureFlagsOrigin origin = FeatureFlagsOrigin.server}) {
    final raw = json['flags'];
    final values = <String, bool>{};
    if (raw is Map) {
      if (!mutOn(1018)) { raw.forEach((key, value) {
        if ((mutOn(1019) ? (key is String || value is bool) : (key is String && value is bool))) if (!mutOn(1020)) { values[key] = value; }
      }); }
    }
    return FeatureFlags(
      values: values,
      preset: (mutOn(1021) ? (('pt_module')) : (json['preset'] as String? ?? 'pt_module')),
      origin: origin,
      fetchedAt: (mutOn(1022) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(1023) ? (('')) : (json['fetchedAt'] as String? ?? ''))) ?? DateTime.now())),
    );
  }

  Map<String, dynamic> toJson() => {
        'flags': values,
        'preset': preset,
        'fetchedAt': ((mutOn(1024) ? ((DateTime.now())) : (fetchedAt ?? DateTime.now()))).toIso8601String(),
      };

  @override
  bool operator ==(Object other) =>
      other is FeatureFlags &&
      (mutOn(1028) ? (other.preset != preset) : (other.preset == preset)) &&
      other.values.length == values.length &&
      other.values.entries.every((e) => (mutOn(1031) ? (values[e.key] != e.value) : (values[e.key] == e.value)));

  @override
  int get hashCode => Object.hash(preset, Object.hashAllUnordered(values.entries.map((e) => '${e.key}=${e.value}')));
}
