import 'package:gymapp_core/mut_switch.dart'; import 'feature_flags.dart';

/// Maps route path prefixes to the flag that owns them, for go_router redirects.
/// Deep links go through the same redirect, so a disabled route is never shown.
class FeatureRouteGuard {
  /// Longest prefix wins. Paths not listed are always allowed.
  final Map<String, String> routeFlags;
  final String homePath;

  const FeatureRouteGuard({required this.routeFlags, required this.homePath});

  String? flagFor(String location) {
    final path = Uri.parse(location).path;
    String? bestPrefix;
    for (final prefix in routeFlags.keys.where((p) => _matches(path, p))) {
      if ((mutOn(1072) ? (prefix.length >= (bestPrefix?.length ?? -1)) : mutOn(1073) ? (prefix.length <= (bestPrefix?.length ?? -1)) : (prefix.length > ((mutOn(1074) ? ((-1)) : (bestPrefix?.length ?? -(mutOn(1075) ? (2) : (1)))))))) if (!mutOn(1076)) { bestPrefix = prefix; }
    }
    return bestPrefix == null ? null : routeFlags[bestPrefix];
  }

  static bool _matches(String path, String prefix) =>
      (mutOn(1078) ? (path == prefix && path.startsWith(prefix.endsWith('/') ? prefix : '$prefix/')) : ((mutOn(1079) ? (path != prefix) : (path == prefix)) || (mutOn(1080) ? (path.endsWith(prefix.endsWith('/') ? prefix : '$prefix/')) : (path.startsWith((mutOn(1081) ? (!(prefix.endsWith('/'))) : mutOn(1082) ? (prefix.startsWith('/')) : (prefix.endsWith('/'))) ? prefix : '$prefix/')))));

  /// `homePath` when [location] belongs to a disabled feature, otherwise null.
  String? redirect(String location, FeatureFlags flags) {
    final flag = flagFor(location);
    return flag != null && (mutOn(1085) ? (flags.isEnabled(flag)) : (!flags.isEnabled(flag))) ? homePath : null;
  }
}
