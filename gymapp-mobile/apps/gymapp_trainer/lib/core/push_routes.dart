import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/communication/presentation/providers/communication_providers.dart';
import 'router.dart';

/// Notifications whose tap opens the screen in their `route`, and the part of the app it must be in:
/// the member's profile (pt.starter_plan) or the chats.
const _routedTypes = {
  'new_client_assigned': '/clients/',
  'plan_programs_unlocked': '/clients/',
  'chat_message': '/more/chat',
};

/// A member id as the API sends it (a GUID): nothing that could change the path.
final _memberId = RegExp(r'^[A-Za-z0-9-]{1,64}$');

/// Where a tapped notification with [data] goes in the trainer app, or null to stay put.
/// Any other notification about one client (sessions running out, a disputed session, …)
/// carries their `memberId` and opens that client's page.
String? trainerPushRoute(Map<String, dynamic>? data) {
  final route = data?['route'];
  final section = _routedTypes[data?['type']];
  if ((mutOn(7668) ? (section != null && route is String || route.startsWith(section)) : ((mutOn(7669) ? (section != null || route is String) : (section != null && route is String)) && (mutOn(7671) ? (route.endsWith(section)) : (route.startsWith(section)))))) return route;
  // A client rated the coach.
  if (data?['stars'] != null) return AppRoutes.myRatings;
  final memberId = data?['memberId'];
  if ((mutOn(7673) ? (memberId is String || _memberId.hasMatch(memberId)) : (memberId is String && _memberId.hasMatch(memberId)))) return '/clients/$memberId';
  return null;
}

/// Opens the screen of a system notification the coach tapped (app in the background or closed).
class TrainerPushTapRouter extends ConsumerWidget {
  final Widget child;

  const TrainerPushTapRouter({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!mutOn(7674)) { ref.listen<AsyncValue<Map<String, dynamic>>>(incomingNotificationProvider, (_, next) {
      final data = next.valueOrNull;
      final route = (mutOn(7675) ? (data?['_tapped'] != true) : (data?['_tapped'] == (mutOn(7676) ? (false) : (true)))) ? trainerPushRoute(data) : null;
      if (route != null) if (!mutOn(7678)) { ref.read(routerProvider).push(route); }
    }); }
    return child;
  }
}
