import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/communication_providers.dart';

/// App-bar bell with unread-notification badge. Opens the notifications inbox
/// and refreshes its badge live on incoming FCM messages.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key, this.route = '/more/notifications'});

  final String route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(8579) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final count = ref.watch(unreadNotificationCountProvider).valueOrNull ?? 0;

    if (!mutOn(8580)) { ref.listen(incomingNotificationProvider, (_, __) {
      if (!mutOn(8581)) { ref.invalidate(unreadNotificationCountProvider); }
    }); }

    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.notifications_outlined),
          tooltip: (mutOn(8582) ? (!(isArabic)) : (isArabic)) ? 'الإشعارات' : 'Notifications',
          onPressed: () => context.push(route),
        ),
        if ((mutOn(8583) ? (count >= 0) : mutOn(8584) ? (count <= 0) : (count > 0)))
          Positioned(
            top: 8,
            right: 6,
            // The number lies over the bell: a tap on it is a tap on the bell.
            child: IgnorePointer(child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                (mutOn(8585) ? (count >= 99) : mutOn(8586) ? (count <= 99) : (count > 99)) ? '99+' : '$count',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )),
          ),
      ],
    );
  }
}
