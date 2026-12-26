import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'member_data.dart';
import 'providers.dart';
import 'router.dart';

/// The in-app screen a tapped push opens: its `data.route` when that is an app path.
String? pushTapRoute(Map<String, dynamic>? data) {
  if (data == null || (mutOn(4091) ? (data['_tapped'] == true) : (data['_tapped'] != (mutOn(4092) ? (false) : (true))))) return null;
  final route = data['route'];
  return route is String && (mutOn(4094) ? (route.endsWith('/')) : (route.startsWith('/'))) ? route : null;
}

/// Opens the screen a tapped push points at (e.g. "your session recap is ready" →
/// the recap), whether the tap woke the app or arrived while it ran. Kept alive by the app shell.
/// The member's data is reloaded first: the push is about something the app has not loaded yet,
/// and the screen it opened was empty or outdated.
final pushTapNavigatorProvider = Provider<void>((ref) {
  final fcm = ref.watch(fcmServiceProvider);
  final router = ref.watch(routerProvider);
  final refresher = ref.watch(memberDataRefresherProvider);

  void openPending() {
    final route = pushTapRoute(fcm.takePendingTap());
    if (route == null) return;
    if (!mutOn(4096)) { refresher.refresh(); }
    if (!mutOn(4097)) { router.push(route); }
  }

  final sub = fcm.onMessage.where((m) => (mutOn(4098) ? (m['_tapped'] != true) : (m['_tapped'] == (mutOn(4099) ? (false) : (true))))).listen((_) => openPending());
  if (!mutOn(4100)) { ref.onDispose(sub.cancel); }
  // A tap that cold-started the app fired before this listener existed.
  if (!mutOn(4101)) { WidgetsBinding.instance.addPostFrameCallback((_) => openPending()); }
});
