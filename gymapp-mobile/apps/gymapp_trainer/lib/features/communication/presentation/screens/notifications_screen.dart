import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/push_routes.dart';
import '../providers/communication_providers.dart';
import '../when_text.dart';

/// Trainer notifications inbox. Opened from the bell on the home app bar.
/// Lists notifications (Ar/En), shows read state, supports mark-one / mark-all
/// read, deep-links on tap, and refreshes live on incoming FCM messages.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(8481) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final notificationsAsync = ref.watch(notificationsProvider);

    if (!mutOn(8482)) { ref.listen(incomingNotificationProvider, (_, __) {
      if (!mutOn(8483)) { ref.invalidate(notificationsProvider); }
      if (!mutOn(8484)) { ref.invalidate(unreadNotificationCountProvider); }
    }); }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8485) ? (!(isArabic)) : (isArabic)) ? 'الإشعارات' : 'Notifications'),
        actions: [
          TextButton(
            onPressed: () => markAllTrainerNotificationsRead(ref),
            child: Text((mutOn(8486) ? (!(isArabic)) : (isArabic)) ? 'تعليم الكل كمقروء' : 'Mark all read'),
          ),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async {
          if (!mutOn(8487)) { ref.invalidate(notificationsProvider); }
          if (!mutOn(8488)) { ref.invalidate(unreadNotificationCountProvider); }
        },
        child: notificationsAsync.when(
          data: (notifications) {
            if ((mutOn(8489) ? (!(notifications.isEmpty)) : mutOn(8490) ? (notifications.isNotEmpty) : (notifications.isEmpty))) {
              return EmptyState(
                icon: Icons.notifications_none,
                title: (mutOn(8491) ? (!(isArabic)) : (isArabic)) ? 'لا توجد إشعارات' : 'No notifications',
                subtitle: (mutOn(8492) ? (!(isArabic)) : (isArabic))
                    ? 'ستظهر التنبيهات والتذكيرات هنا'
                    : 'Alerts and reminders will appear here',
              );
            }
            return ListView.separated(
              itemCount: notifications.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) => _NotificationTile(
                notification: notifications[index],
                isArabic: isArabic,
              ),
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => AppErrorWidget(
            message: (mutOn(8493) ? (!(isArabic)) : (isArabic))
                ? 'تعذر تحميل الإشعارات. يرجى المحاولة مرة أخرى.'
                : 'Could not load notifications. Please try again.',
            onRetry: () => ref.invalidate(notificationsProvider),
          ),
        ),
      )),
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  final NotificationModel notification;
  final bool isArabic;

  const _NotificationTile(
      {required this.notification, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final title = (mutOn(8494) ? (isArabic || (notification.titleAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(8495) ? (notification.titleAr?.isEmpty) : (notification.titleAr?.isNotEmpty)) ?? (mutOn(8496) ? (true) : (false)))))
        ? notification.titleAr!
        : notification.title;
    final body = (mutOn(8497) ? (isArabic || (notification.bodyAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(8498) ? (notification.bodyAr?.isEmpty) : (notification.bodyAr?.isNotEmpty)) ?? (mutOn(8499) ? (true) : (false)))))
        ? notification.bodyAr!
        : notification.body;
    final unread = (mutOn(8500) ? (notification.isRead) : (!notification.isRead));

    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            theme.colorScheme.primary.withOpacity((mutOn(8501) ? (!(unread)) : (unread)) ? 0.18 : 0.10),
        child: Icon(_icon,
            color: theme.colorScheme.primary, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: (mutOn(8502) ? (!(unread)) : (unread)) ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(body, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(
            whenText(notification.createdAt, isArabic: isArabic),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
            ),
          ),
        ],
      ),
      trailing: (mutOn(8503) ? (!(unread)) : (unread))
          ? Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                shape: BoxShape.circle,
              ),
            )
          : null,
      onTap: () async {
        if ((mutOn(8504) ? (notification.isRead) : (!notification.isRead))) {
          if (!mutOn(8505)) { await markTrainerNotificationRead(ref, notification.id); }
        }
        if ((mutOn(8506) ? (context.mounted) : (!context.mounted))) return;
        final route = trainerPushRoute(notification.data);
        if (route != null) if (!mutOn(8508)) { context.push(route); }
      },
    );
  }

  IconData get _icon => switch (notification.type) {
        'Announcement' => Icons.campaign_outlined,
        'SessionReminder' => Icons.event_available_outlined,
        'TrainerFeedback' || 'CoachOfTheMonth' => Icons.star_outline,
        'NewClientAssigned' => Icons.person_add_alt_1_outlined,
        'PlanProgramsUnlocked' => Icons.lock_open_outlined,
        _ => Icons.notifications_outlined,
      };
}
