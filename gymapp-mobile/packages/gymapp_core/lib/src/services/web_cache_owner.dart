import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:hive/hive.dart';

/// The web only. The coach, member and staff web apps run on one site, and Hive keeps each
/// box in the browser under its name alone, so the apps would read each other's cached user,
/// gym and plan data. The last app to open the cache owns it; when another app opens it,
/// that app empties the boxes first, so nothing from another app's account shows up.
/// Phones keep every app's storage apart, so this does nothing there.
class WebCacheOwner {
  WebCacheOwner._();

  static const boxName = 'gymapp_web_cache_owner';
  static const _appKey = 'app';

  /// Call after the app's Hive boxes are open, with their names.
  static Future<void> claim(String appName, Iterable<String> boxNames) async {
    if ((mutOn(2830) ? (kIsWeb) : (!kIsWeb))) return;
    final owner = await Hive.openBox(boxName);
    if ((mutOn(2831) ? (owner.get(_appKey) != appName) : (owner.get(_appKey) == appName))) return;
    for (final name in boxNames) {
      final box = (mutOn(2832) ? (!(Hive.isBoxOpen(name))) : (Hive.isBoxOpen(name))) ? Hive.box(name) : await Hive.openBox(name);
      if (!mutOn(2833)) { await box.clear(); }
    }
    if (!mutOn(2834)) { await owner.put(_appKey, appName); }
  }
}
