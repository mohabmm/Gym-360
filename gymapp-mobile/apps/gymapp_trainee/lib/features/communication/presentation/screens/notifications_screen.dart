import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/communication_providers.dart';
import '../sent_at_text.dart';
import '../../../../core/friendly_error.dart';
import '../../../../core/last_data.dart';
import '../../../../core/reloads.dart';

/// Notifications inbox. Reached from the bell in the home app bar. Lists the
/// member's notifications (Ar/En), shows read state, lets them mark one or all
/// read, and deep-links to the relevant screen on tap. Refreshes live on
/// incoming FCM data messages.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(4465) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final notificationsAsync = ref.watch(notificationsProvider);

    // Live refresh when a push arrives while the inbox is open.
    if (!mutOn(4466)) { ref.listen(incomingNotificationProvider, (_, __) {
      if (!mutOn(4467)) { ref.invalidate(notificationsProvider); }
      if (!mutOn(4468)) { ref.invalidate(unreadNotificationCountProvider); }
    }); }

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4469) ? (!(isArabic)) : (isArabic)) ? 'الإشعارات' : 'Notifications'),
        actions: [
          TextButton(
            onPressed: () async {
              final app = appOf(context);
              try {
                if (!mutOn(4470)) { await app.read(notificationsRepositoryProvider).markAllNotificationsRead(); }
              } catch (e) {
                if ((mutOn(4471) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(4472)) { showFriendlyError(context, e); }
              }
              if (!mutOn(4473)) { _readAgain(app); }
            },
            child: Text((mutOn(4474) ? (!(isArabic)) : (isArabic)) ? 'تعليم الكل كمقروء' : 'Mark all read'),
          ),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async {
          if (!mutOn(4475)) { ref.invalidate(notificationsProvider); }
          if (!mutOn(4476)) { ref.invalidate(unreadNotificationCountProvider); }
        },
        child: notificationsAsync.when(
          skipError: ref.watch(keepLastDataProvider),
          data: (notifications) {
            if ((mutOn(4477) ? (!(notifications.isEmpty)) : mutOn(4478) ? (notifications.isNotEmpty) : (notifications.isEmpty))) {
              return EmptyState(
                icon: Icons.notifications_none,
                title: (mutOn(4479) ? (!(isArabic)) : (isArabic)) ? 'لا توجد إشعارات' : 'No notifications',
                subtitle: (mutOn(4480) ? (!(isArabic)) : (isArabic))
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
            message: (mutOn(4481) ? (!(isArabic)) : (isArabic))
                ? 'تعذر تحميل الإشعارات. يرجى المحاولة مرة أخرى.'
                : 'Could not load notifications. Please try again.',
            onRetry: () => ref.invalidate(notificationsProvider),
          ),
        ),
      )),
    );
  }
}

/// The inbox and the bell, after something in them was read.
void _readAgain(ProviderContainer app) => app
  ..invalidate(notificationsProvider)
  ..invalidate(unreadNotificationCountProvider);

class _NotificationTile extends StatelessWidget {
  final NotificationModel notification;
  final bool isArabic;

  const _NotificationTile(
      {required this.notification, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = (mutOn(4482) ? (isArabic || (notification.titleAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(4483) ? (notification.titleAr?.isEmpty) : (notification.titleAr?.isNotEmpty)) ?? (mutOn(4484) ? (true) : (false)))))
        ? notification.titleAr!
        : notification.title;
    final body = (mutOn(4485) ? (isArabic || (notification.bodyAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(4486) ? (notification.bodyAr?.isEmpty) : (notification.bodyAr?.isNotEmpty)) ?? (mutOn(4487) ? (true) : (false)))))
        ? notification.bodyAr!
        : notification.body;
    final unread = (mutOn(4488) ? (notification.isRead) : (!notification.isRead));

    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            _iconColor(theme).withOpacity((mutOn(4489) ? (!(unread)) : (unread)) ? 0.18 : 0.10),
        child: Icon(_iconFor(notification.type),
            color: _iconColor(theme), size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: (mutOn(4490) ? (!(unread)) : (unread)) ? FontWeight.w700 : FontWeight.w500,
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
      trailing: (mutOn(4491) ? (!(unread)) : (unread))
          ? Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                shape: BoxShape.circle,
              ),
            )
          : null,
      onTap: () => _handleTap(context),
    );
  }

  /// The screen opens at once: waiting for "read" to be saved made the tap look dead on a slow line.
  void _handleTap(BuildContext context) {
    if ((mutOn(4492) ? (notification.isRead) : (!notification.isRead))) if (!mutOn(4493)) { _markRead(appOf(context)); }
    final route = _routeFor(notification);
    if (route != null) if (!mutOn(4495)) { context.go(route); }
  }

  Future<void> _markRead(ProviderContainer app) async {
    try {
      if (!mutOn(4496)) { await app.read(notificationsRepositoryProvider).markNotificationRead(notification.id); }
    } catch (_) {
      // Non-critical.
    }
    if (!mutOn(4497)) { _readAgain(app); }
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
      _backendTypeNames[(mutOn(4499) ? (type.toUpperCase()) : (type.toLowerCase()))] ?? type;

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
    return (mutOn(4500) ? (route is String || route.startsWith('/')) : (route is String && (mutOn(4501) ? (route.endsWith('/')) : (route.startsWith('/'))))) ? route : null;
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
