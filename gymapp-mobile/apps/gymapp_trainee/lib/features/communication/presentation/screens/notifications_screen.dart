import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/communication_providers.dart';
import '../sent_at_text.dart';
import '../../../../core/friendly_error.dart';
import '../../../../core/last_data.dart';
import '../../../../core/member_data.dart';
import '../../../../core/reloads.dart';

/// Notifications inbox. Reached from the bell in the home app bar. Lists the
/// member's notifications (Ar/En), shows read state, lets them mark one or all
/// read, and deep-links to the relevant screen on tap. Refreshes live on
/// incoming FCM data messages.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    // Asked for again each time it is opened: on the web nothing tells the app of a new notice.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(notificationsProvider).hasValue) _readAgain(appOf(context));
    });
  }

  Future<void> _markAllRead() async {
    final app = appOf(context);
    try {
      await app.read(notificationsRepositoryProvider).markAllNotificationsRead();
    } catch (e) {
      if (mounted) showFriendlyError(context, e);
    }
    _readAgain(app);
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final notificationsAsync = ref.watch(notificationsProvider);

    // Live refresh when a push arrives while the inbox is open.
    ref.listen(incomingNotificationProvider, (_, __) {
      ref.invalidate(notificationsProvider);
      ref.invalidate(unreadNotificationCountProvider);
    });

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(isArabic ? 'الإشعارات' : 'Notifications')),
        actions: [
          _MarkAllRead(isArabic: isArabic, onPressed: _markAllRead),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(notificationsProvider);
          ref.invalidate(unreadNotificationCountProvider);
        },
        child: notificationsAsync.when(
          skipError: ref.watch(keepLastDataProvider),
          data: (notifications) {
            if (notifications.isEmpty) {
              return EmptyState(
                icon: Icons.notifications_none,
                title: isArabic ? 'لا توجد إشعارات' : 'No notifications',
                subtitle: isArabic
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
            message: isArabic
                ? 'ماقدرناش نحمّل الإشعارات. جرّب تاني.'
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
    final title = isArabic && (notification.titleAr?.isNotEmpty ?? false)
        ? notification.titleAr!
        : notification.title;
    final body = isArabic && (notification.bodyAr?.isNotEmpty ?? false)
        ? notification.bodyAr!
        : notification.body;
    final unread = !notification.isRead;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            _iconColor(theme).withOpacity(unread ? 0.18 : 0.10),
        child: Icon(_iconFor(notification.type),
            color: _iconColor(theme), size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(body),
          const SizedBox(height: 2),
          Text(
            sentAtText(notification.createdAt, isArabic: isArabic),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
            ),
          ),
        ],
      ),
      trailing: unread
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
    if (!notification.isRead) _markRead(appOf(context));
    final route = _routeFor(notification);
    if (route == null) return;
    // The notice is about something the app loaded before it came.
    appOf(context).read(memberDataRefresherProvider).refresh();
    context.push(route);
  }

  Future<void> _markRead(ProviderContainer app) async {
    try {
      await app.read(notificationsRepositoryProvider).markNotificationRead(notification.id);
    } catch (_) {
      // Non-critical.
    }
    _readAgain(app);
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
      _backendTypeNames[type.toLowerCase()] ?? type;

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
    return route is String && route.startsWith('/') ? route : null;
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
      case 'PackageOpened':
      case 'TrialFollowUp':
        return Icons.card_membership_outlined;
      case 'SessionRecap':
        return Icons.event_available_outlined;
      case 'TrainingPlan':
      case 'TrialRecap':
        return Icons.fitness_center_outlined;
      case 'MealPlan':
        return Icons.restaurant_outlined;
      case 'Account':
        return Icons.lock_outline;
      default:
        return Icons.notifications_outlined;
    }
  }

  Color _iconColor(ThemeData theme) => theme.colorScheme.primary;
}

/// In words, or as an icon where big letters would leave no room for the name of the page.
class _MarkAllRead extends StatelessWidget {
  final bool isArabic;
  final VoidCallback onPressed;

  const _MarkAllRead({required this.isArabic, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final words = isArabic ? 'تعليم الكل كمقروء' : 'Mark all read';
    final bigLetters = MediaQuery.textScalerOf(context).scale(10) > 12;
    return bigLetters
        ? IconButton(icon: const Icon(Icons.done_all), tooltip: words, onPressed: onPressed)
        : TextButton(onPressed: onPressed, child: Text(words));
  }
}
