import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/communication_providers.dart';
import '../sent_at_text.dart';
import '../../../../core/friendly_error.dart';
import '../../../../core/last_data.dart';

/// Notifications inbox. Reached from the bell in the home app bar. Lists the
/// member's notifications (Ar/En), shows read state, lets them mark one or all
/// read, and deep-links to the relevant screen on tap. Refreshes live on
/// incoming FCM data messages.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(4418) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final notificationsAsync = ref.watch(notificationsProvider);

    // Live refresh when a push arrives while the inbox is open.
    if (!mutOn(4419)) { ref.listen(incomingNotificationProvider, (_, __) {
      if (!mutOn(4420)) { ref.invalidate(notificationsProvider); }
      if (!mutOn(4421)) { ref.invalidate(unreadNotificationCountProvider); }
    }); }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4422) ? (!(isArabic)) : (isArabic)) ? 'الإشعارات' : 'Notifications'),
        actions: [
          TextButton(
            onPressed: () async {
              final repo = ref.read(notificationsRepositoryProvider);
              try {
                if (!mutOn(4423)) { await repo.markAllNotificationsRead(); }
              } catch (e) {
                if ((mutOn(4424) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(4425)) { showFriendlyError(context, e); }
              }
              if (!mutOn(4426)) { ref.invalidate(notificationsProvider); }
              if (!mutOn(4427)) { ref.invalidate(unreadNotificationCountProvider); }
            },
            child: Text((mutOn(4428) ? (!(isArabic)) : (isArabic)) ? 'تعليم الكل كمقروء' : 'Mark all read'),
          ),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async {
          if (!mutOn(4429)) { ref.invalidate(notificationsProvider); }
          if (!mutOn(4430)) { ref.invalidate(unreadNotificationCountProvider); }
        },
        child: notificationsAsync.when(
          skipError: ref.watch(keepLastDataProvider),
          data: (notifications) {
            if ((mutOn(4431) ? (!(notifications.isEmpty)) : mutOn(4432) ? (notifications.isNotEmpty) : (notifications.isEmpty))) {
              return EmptyState(
                icon: Icons.notifications_none,
                title: (mutOn(4433) ? (!(isArabic)) : (isArabic)) ? 'لا توجد إشعارات' : 'No notifications',
                subtitle: (mutOn(4434) ? (!(isArabic)) : (isArabic))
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
            message: (mutOn(4435) ? (!(isArabic)) : (isArabic))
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
    final title = (mutOn(4436) ? (isArabic || (notification.titleAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(4437) ? (notification.titleAr?.isEmpty) : (notification.titleAr?.isNotEmpty)) ?? (mutOn(4438) ? (true) : (false)))))
        ? notification.titleAr!
        : notification.title;
    final body = (mutOn(4439) ? (isArabic || (notification.bodyAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(4440) ? (notification.bodyAr?.isEmpty) : (notification.bodyAr?.isNotEmpty)) ?? (mutOn(4441) ? (true) : (false)))))
        ? notification.bodyAr!
        : notification.body;
    final unread = (mutOn(4442) ? (notification.isRead) : (!notification.isRead));

    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            _iconColor(theme).withOpacity((mutOn(4443) ? (!(unread)) : (unread)) ? 0.18 : 0.10),
        child: Icon(_iconFor(notification.type),
            color: _iconColor(theme), size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: (mutOn(4444) ? (!(unread)) : (unread)) ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(body, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(
            sentAtText(notification.createdAt, isArabic: isArabic),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
            ),
          ),
        ],
      ),
      trailing: (mutOn(4445) ? (!(unread)) : (unread))
          ? Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                shape: BoxShape.circle,
              ),
            )
          : null,
      onTap: () => _handleTap(context, ref),
    );
  }

  Future<void> _handleTap(BuildContext context, WidgetRef ref) async {
    // Mark read first so the badge/list update even if navigation no-ops.
    if ((mutOn(4446) ? (notification.isRead) : (!notification.isRead))) {
      final repo = ref.read(notificationsRepositoryProvider);
      try {
        if (!mutOn(4447)) { await repo.markNotificationRead(notification.id); }
      } catch (_) {
        // Non-critical.
      }
      if (!mutOn(4448)) { ref.invalidate(notificationsProvider); }
      if (!mutOn(4449)) { ref.invalidate(unreadNotificationCountProvider); }
    }
    if ((mutOn(4450) ? (context.mounted) : (!context.mounted))) return;
    final route = _routeFor(notification);
    if (route != null) if (!mutOn(4452)) { context.go(route); }
  }

  /// Deep-link target per notification type. Returns null when there is no
  /// dedicated screen (the tile just marks itself read).
  String? _routeFor(NotificationModel n) {
    // An explicit screen from the backend wins over the type default.
    final dataRoute = _dataRoute(n);
    if (dataRoute != null) return dataRoute;
    switch (_canonicalType(n.type)) {
      case NotificationType.newMessage:
        return '/more/chat';
      case NotificationType.announcement:
        return '/more/announcements';
      case NotificationType.sessionReminder:
      case NotificationType.sessionBooked:
      case NotificationType.sessionCancelled:
      case NotificationType.bookingAccepted:
      case NotificationType.bookingRejected:
        return '/schedule';
      case NotificationType.workoutAssigned:
        return '/workouts';
      case NotificationType.membershipExpiring:
      case NotificationType.membershipExpired:
      case NotificationType.packageLow:
      case NotificationType.packageExhausted:
        return '/more/membership';
      default:
        return null;
    }
  }

  /// The in-app list carries the backend enum name (e.g. `SessionReminder`,
  /// `Message`), while push payloads use the snake_case [NotificationType]
  /// values. Map the backend names onto those so both reach the same screen.
  static String _canonicalType(String type) =>
      _backendTypeNames[(mutOn(4454) ? (type.toUpperCase()) : (type.toLowerCase()))] ?? type;

  static const Map<String, String> _backendTypeNames = {
    'sessionreminder': NotificationType.sessionReminder,
    'sessionconfirmation': NotificationType.sessionBooked,
    'classbooked': NotificationType.sessionBooked,
    'announcement': NotificationType.announcement,
    'message': NotificationType.newMessage,
    'workoutassigned': NotificationType.workoutAssigned,
    'membershipexpiry': NotificationType.membershipExpiring,
    'packagelow': NotificationType.packageLow,
    'paymentreceived': NotificationType.paymentRecorded,
  };

  /// Newer notifications carry their screen in `data.route` (e.g. "/plan" for a training plan).
  static String? _dataRoute(NotificationModel n) {
    final route = n.data?['route'];
    return (mutOn(4455) ? (route is String || route.startsWith('/')) : (route is String && (mutOn(4456) ? (route.endsWith('/')) : (route.startsWith('/'))))) ? route : null;
  }

  IconData _iconFor(String type) {
    switch (_canonicalType(type)) {
      case NotificationType.newMessage:
        return Icons.chat_bubble_outline;
      case NotificationType.announcement:
        return Icons.campaign_outlined;
      case NotificationType.sessionReminder:
      case NotificationType.sessionBooked:
      case NotificationType.bookingAccepted:
        return Icons.event_available_outlined;
      case NotificationType.sessionCancelled:
      case NotificationType.bookingRejected:
        return Icons.event_busy_outlined;
      case NotificationType.workoutAssigned:
        return Icons.fitness_center_outlined;
      case NotificationType.membershipExpiring:
      case NotificationType.membershipExpired:
      case NotificationType.packageLow:
      case NotificationType.packageExhausted:
        return Icons.card_membership_outlined;
      case NotificationType.paymentRecorded:
        return Icons.receipt_long_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  Color _iconColor(ThemeData theme) => theme.colorScheme.primary;
}
