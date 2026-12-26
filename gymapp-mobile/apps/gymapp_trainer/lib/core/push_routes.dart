import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/communication/presentation/providers/communication_providers.dart';
import 'router.dart';

/// Notifications whose tap opens the screen in their `route` (pt.starter_plan: the member's profile).
const _routedTypes = {'new_client_assigned', 'plan_programs_unlocked'};

/// A member id as the API sends it (a GUID): nothing that could change the path.
final _memberId = RegExp(r'^[A-Za-z0-9-]{1,64}$');

/// Where a tapped notification with [data] goes in the trainer app, or null to stay put.
/// Any other notification about one client (sessions running out, a disputed session, …)
/// carries their `memberId` and opens that client's page.
String? trainerPushRoute(Map<String, dynamic>? data) {
  final route = data?['route'];
  if ((mutOn(7912) ? (_routedTypes.contains(data?['type']) && route is String || route.startsWith('/clients/')) : ((mutOn(7913) ? (_routedTypes.contains(data?['type']) || route is String) : (_routedTypes.contains(data?['type']) && route is String)) && (mutOn(7914) ? (route.endsWith('/clients/')) : (route.startsWith('/clients/')))))) return route;
  final memberId = data?['memberId'];
  if ((mutOn(7915) ? (memberId is String || _memberId.hasMatch(memberId)) : (memberId is String && _memberId.hasMatch(memberId)))) return '/clients/$memberId';
  return null;
}

/// Opens the screen of a system notification the coach tapped (app in the background or closed).
class TrainerPushTapRouter extends ConsumerWidget {
  final Widget child;

  const TrainerPushTapRouter({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!mutOn(7916)) { ref.listen<AsyncValue<Map<String, dynamic>>>(incomingNotificationProvider, (_, next) {
      final data = next.valueOrNull;
      final route = (mutOn(7917) ? (data?['_tapped'] != true) : (data?['_tapped'] == (mutOn(7918) ? (false) : (true)))) ? trainerPushRoute(data) : null;
      if (route != null) if (!mutOn(7920)) { ref.read(routerProvider).push(route); }
    }); }
    return child;
  }
}
