import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/communication/presentation/providers/communication_providers.dart';
import 'router.dart';

/// Notifications whose tap opens the screen in their `route`, and the part of the app it must be in:
/// the member's profile (pt.starter_plan), the chats or the settings.
const _routedTypes = {
  'new_client_assigned': '/clients/',
  'plan_programs_unlocked': '/clients/',
  'chat_message': '/more/chat',
  'new_password': AppRoutes.settings,
};

/// An id as the API sends it (a GUID): nothing that could change the path.
final _plainId = RegExp(r'^[A-Za-z0-9-]{1,64}$');

String? _idIn(Map<String, dynamic>? data, String name) {
  final id = data?[name];
  return id is String && _plainId.hasMatch(id) ? id : null;
}

/// Where a tapped notification with [data] goes in the trainer app, or null to stay put.
/// Any other notification about one client (sessions running out, a disputed session, …)
/// carries their `memberId` and opens that client's page.
String? trainerPushRoute(Map<String, dynamic>? data) {
  final route = data?['route'];
  final section = _routedTypes[data?['type']];
  if (section != null && route is String && route.startsWith(section)) return route;
  // A client rated the coach.
  if (data?['stars'] != null) return AppRoutes.myRatings;
  final memberId = _idIn(data, 'memberId');
  return memberId == null ? null : _clientPage(memberId, data);
}

/// The client's page; for what they wrote after a session, at that session.
String _clientPage(String memberId, Map<String, dynamic>? data) {
  final sessionId = data?['type'] == 'session_note' ? _idIn(data, 'sessionId') : null;
  return sessionId == null ? '/clients/$memberId' : AppRoutes.clientSession(memberId, sessionId);
}

/// Opens the screen of a system notification the coach tapped (app in the background or closed).
class TrainerPushTapRouter extends ConsumerWidget {
  final Widget child;

  const TrainerPushTapRouter({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<Map<String, dynamic>>>(incomingNotificationProvider, (_, next) {
      final data = next.valueOrNull;
      final route = data?['_tapped'] == true ? trainerPushRoute(data) : null;
      if (route != null) ref.read(routerProvider).push(route);
    });
    return child;
  }
}
