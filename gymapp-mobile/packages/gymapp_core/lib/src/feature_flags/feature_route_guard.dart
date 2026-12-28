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
      if ((mutOn(1078) ? (prefix.length >= (bestPrefix?.length ?? -1)) : mutOn(1079) ? (prefix.length <= (bestPrefix?.length ?? -1)) : (prefix.length > ((mutOn(1080) ? ((-1)) : (bestPrefix?.length ?? -(mutOn(1081) ? (2) : (1)))))))) if (!mutOn(1082)) { bestPrefix = prefix; }
    }
    return bestPrefix == null ? null : routeFlags[bestPrefix];
  }

  static bool _matches(String path, String prefix) =>
      (mutOn(1084) ? (path == prefix && path.startsWith(prefix.endsWith('/') ? prefix : '$prefix/')) : ((mutOn(1085) ? (path != prefix) : (path == prefix)) || (mutOn(1086) ? (path.endsWith(prefix.endsWith('/') ? prefix : '$prefix/')) : (path.startsWith((mutOn(1087) ? (!(prefix.endsWith('/'))) : mutOn(1088) ? (prefix.startsWith('/')) : (prefix.endsWith('/'))) ? prefix : '$prefix/')))));

  /// `homePath` when [location] belongs to a disabled feature, otherwise null.
  String? redirect(String location, FeatureFlags flags) {
    final flag = flagFor(location);
    return flag != null && (mutOn(1091) ? (flags.isEnabled(flag)) : (!flags.isEnabled(flag))) ? homePath : null;
  }
}
