import 'package:flutter/material.dart';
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
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final notificationsAsync = ref.watch(notificationsProvider);

    ref.listen(incomingNotificationProvider, (_, __) {
      ref.invalidate(notificationsProvider);
      ref.invalidate(unreadNotificationCountProvider);
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'الإشعارات' : 'Notifications'),
        actions: [
          TextButton(
            onPressed: () => markAllTrainerNotificationsRead(ref),
            child: Text(isArabic ? 'تعليم الكل كمقروء' : 'Mark all read'),
          ),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(notificationsProvider);
          ref.invalidate(unreadNotificationCountProvider);
        },
        child: notificationsAsync.when(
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
            theme.colorScheme.primary.withOpacity(unread ? 0.18 : 0.10),
        child: Icon(_icon,
            color: theme.colorScheme.primary, size: 20),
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
          if (_memberNote case final note? when !body.contains(note)) Text('«$note»', style: theme.textTheme.bodyLarge),
          const SizedBox(height: 2),
          Text(
            whenText(notification.createdAt, isArabic: isArabic),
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
      onTap: () async {
        if (!notification.isRead) {
          await markTrainerNotificationRead(ref, notification.id);
        }
        if (!context.mounted) return;
        final route = trainerPushRoute(notification.data);
        if (route != null) context.push(route);
      },
    );
  }

  /// What the member wrote after a session, when the notice brings it.
  String? get _memberNote {
    final note = notification.data?['note']?.toString().trim() ?? '';
    return note.isEmpty ? null : note;
  }

  IconData get _icon => switch (notification.type) {
        'Announcement' => Icons.campaign_outlined,
        'SessionReminder' => Icons.event_available_outlined,
        'TrainerFeedback' || 'CoachOfTheMonth' => Icons.star_outline,
        'NewClientAssigned' => Icons.person_add_alt_1_outlined,
        'MemberNews' => Icons.person_outline,
        'PackageLow' => Icons.card_membership_outlined,
        'Account' => Icons.lock_outline,
        'PlanProgramsUnlocked' => Icons.lock_open_outlined,
        _ => Icons.notifications_outlined,
      };
}
