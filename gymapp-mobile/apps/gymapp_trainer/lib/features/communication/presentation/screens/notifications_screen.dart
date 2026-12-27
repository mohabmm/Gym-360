import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/push_routes.dart';
import '../providers/communication_providers.dart';

/// Trainer notifications inbox. Opened from the bell on the home app bar.
/// Lists notifications (Ar/En), shows read state, supports mark-one / mark-all
/// read, deep-links on tap, and refreshes live on incoming FCM messages.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(8742) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final notificationsAsync = ref.watch(notificationsProvider);

    if (!mutOn(8743)) { ref.listen(incomingNotificationProvider, (_, __) {
      if (!mutOn(8744)) { ref.invalidate(notificationsProvider); }
      if (!mutOn(8745)) { ref.invalidate(unreadNotificationCountProvider); }
    }); }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8746) ? (!(isArabic)) : (isArabic)) ? 'الإشعارات' : 'Notifications'),
        actions: [
          TextButton(
            onPressed: () => markAllTrainerNotificationsRead(ref),
            child: Text((mutOn(8747) ? (!(isArabic)) : (isArabic)) ? 'تعليم الكل كمقروء' : 'Mark all read'),
          ),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async {
          if (!mutOn(8748)) { ref.invalidate(notificationsProvider); }
          if (!mutOn(8749)) { ref.invalidate(unreadNotificationCountProvider); }
        },
        child: notificationsAsync.when(
          data: (notifications) {
            if ((mutOn(8750) ? (!(notifications.isEmpty)) : mutOn(8751) ? (notifications.isNotEmpty) : (notifications.isEmpty))) {
              return EmptyState(
                icon: Icons.notifications_none,
                title: (mutOn(8752) ? (!(isArabic)) : (isArabic)) ? 'لا توجد إشعارات' : 'No notifications',
                subtitle: (mutOn(8753) ? (!(isArabic)) : (isArabic))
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
            message: (mutOn(8754) ? (!(isArabic)) : (isArabic))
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
    final title = (mutOn(8755) ? (isArabic || (notification.titleAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(8756) ? (notification.titleAr?.isEmpty) : (notification.titleAr?.isNotEmpty)) ?? (mutOn(8757) ? (true) : (false)))))
        ? notification.titleAr!
        : notification.title;
    final body = (mutOn(8758) ? (isArabic || (notification.bodyAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(8759) ? (notification.bodyAr?.isEmpty) : (notification.bodyAr?.isNotEmpty)) ?? (mutOn(8760) ? (true) : (false)))))
        ? notification.bodyAr!
        : notification.body;
    final unread = (mutOn(8761) ? (notification.isRead) : (!notification.isRead));

    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            theme.colorScheme.primary.withOpacity((mutOn(8762) ? (!(unread)) : (unread)) ? 0.18 : 0.10),
        child: Icon(_iconFor(notification.type),
            color: theme.colorScheme.primary, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: (mutOn(8763) ? (!(unread)) : (unread)) ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(body, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(
            _formatTime(notification.createdAt),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
            ),
          ),
        ],
      ),
      trailing: (mutOn(8764) ? (!(unread)) : (unread))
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
        if ((mutOn(8765) ? (notification.isRead) : (!notification.isRead))) {
          if (!mutOn(8766)) { await markTrainerNotificationRead(ref, notification.id); }
        }
        if ((mutOn(8767) ? (context.mounted) : (!context.mounted))) return;
        final route = _routeFor(notification);
        if (route != null) if (!mutOn(8769)) { context.push(route); }
      },
    );
  }

  /// Deep-link target per type. Null = no dedicated screen (just marks read).
  String? _routeFor(NotificationModel n) {
    switch (n.type) {
      case NotificationType.newMessage:
        return '/more/chat';
      case NotificationType.bookingRequest:
        return '/schedule/booking-requests';
      case NotificationType.sessionReminder:
      case NotificationType.sessionBooked:
      case NotificationType.sessionCancelled:
        return '/schedule';
      case NotificationType.rateTrainer:
        return '/more/ratings';
      default:
        return trainerPushRoute(n.data);
    }
  }

  IconData _iconFor(String type) {
    switch (type) {
      case NotificationType.newMessage:
        return Icons.chat_bubble_outline;
      case NotificationType.announcement:
        return Icons.campaign_outlined;
      case NotificationType.bookingRequest:
      case NotificationType.sessionBooked:
      case NotificationType.sessionReminder:
        return Icons.event_available_outlined;
      case NotificationType.sessionCancelled:
        return Icons.event_busy_outlined;
      case NotificationType.rateTrainer:
        return Icons.star_outline;
      case NotificationType.paymentRecorded:
        return Icons.receipt_long_outlined;
      case 'NewClientAssigned':
        return Icons.person_add_alt_1_outlined;
      case 'PlanProgramsUnlocked':
        return Icons.lock_open_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  String _formatTime(DateTime createdAt) {
    // API timestamps are UTC without a `Z` suffix; plain toLocal() is a no-op
    // on them and showed UTC wall-clock time.
    final local = DateFormatter.apiUtcToLocal(createdAt);
    final now = DateTime.now();
    final isToday = (mutOn(8770) ? (now.year == local.year &&
        now.month == local.month ||
        now.day == local.day) : ((mutOn(8771) ? (now.year == local.year ||
        now.month == local.month) : ((mutOn(8772) ? (now.year != local.year) : (now.year == local.year)) &&
        (mutOn(8773) ? (now.month != local.month) : (now.month == local.month)))) &&
        (mutOn(8774) ? (now.day != local.day) : (now.day == local.day))));
    final locale = (mutOn(8775) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en';
    return (mutOn(8776) ? (!(isToday)) : (isToday))
        ? DateFormat('h:mm a', locale).format(local)
        : DateFormat('MMM d, h:mm a', locale).format(local);
  }
}
