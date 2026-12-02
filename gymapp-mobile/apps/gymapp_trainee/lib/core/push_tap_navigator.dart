import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'router.dart';

/// The in-app screen a tapped push opens: its `data.route` when that is an app path.
String? pushTapRoute(Map<String, dynamic>? data) {
  if (data == null || data['_tapped'] != true) return null;
  final route = data['route'];
  return route is String && route.startsWith('/') ? route : null;
}

/// Opens the screen a tapped push points at (e.g. "your session recap is ready" →
/// the recap), whether the tap woke the app or arrived while it ran. Kept alive by the app shell.
final pushTapNavigatorProvider = Provider<void>((ref) {
  final fcm = ref.watch(fcmServiceProvider);
  final router = ref.watch(routerProvider);

  void openPending() {
    final route = pushTapRoute(fcm.takePendingTap());
    if (route != null) router.push(route);
  }

  final sub = fcm.onMessage.where((m) => m['_tapped'] == true).listen((_) => openPending());
  ref.onDispose(sub.cancel);
  // A tap that cold-started the app fired before this listener existed.
  WidgetsBinding.instance.addPostFrameCallback((_) => openPending());
});
