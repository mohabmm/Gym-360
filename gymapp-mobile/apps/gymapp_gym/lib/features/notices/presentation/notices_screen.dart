import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../data/notices.dart';
import '../notice_place.dart';

/// Everything the desk was told: a request to buy, a session to check, a package that is used up. A tap
/// opens the page the notice is about.
class NoticesScreen extends ConsumerWidget {
  const NoticesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final notices = ref.watch(noticesProvider);
    final anyNew = notices.valueOrNull?.any((n) => !n.isRead) ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'الإشعارات' : 'Notifications'),
        actions: [
          if (anyNew)
            TextButton(
              onPressed: () => markNoticesRead(ProviderScope.containerOf(context, listen: false)),
              child: Text(isArabic ? 'قريت الكل' : 'Mark all read'),
            ),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () => ref.refresh(noticesProvider.future),
        child: notices.when(
          skipError: true,
          data: (list) => list.isEmpty ? _nothing(isArabic) : _list(list),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => AppErrorWidget(
            message: isArabic ? 'تعذر تحميل الإشعارات' : 'Could not load the notifications',
            onRetry: () => ref.invalidate(noticesProvider),
          ),
        ),
      )),
    );
  }

  Widget _list(List<NotificationModel> list) => ListView.separated(
        itemCount: list.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) => _NoticeTile(list[i], key: ValueKey('notice-${list[i].id}')),
      );

  Widget _nothing(bool isArabic) => ListView(children: [
        const SizedBox(height: 60),
        EmptyState(
          icon: Icons.notifications_none,
          title: isArabic ? 'لا توجد إشعارات' : 'No notifications',
          subtitle: isArabic ? 'طلبات الشراء والحصص المحتاجة مراجعة هتظهر هنا.' : 'Requests to buy and sessions to check show up here.',
        ),
      ]);
}

class _NoticeTile extends ConsumerWidget {
  final NotificationModel notice;

  const _NoticeTile(this.notice, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final place = ref.watch(noticePlaceProvider)(notice.data);
    final isNew = !notice.isRead;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.primary.withValues(alpha: isNew ? 0.18 : 0.08),
        child: Icon(_iconOf(notice.data?['type']), color: theme.colorScheme.primary, size: 20),
      ),
      title: Text(
        _inLanguage(isArabic, notice.titleAr, notice.title),
        style: TextStyle(fontWeight: isNew ? FontWeight.w700 : FontWeight.w500),
      ),
      subtitle: Text('${_inLanguage(isArabic, notice.bodyAr, notice.body)}\n${_when(notice.createdAt, isArabic)}'),
      trailing: isNew
          ? CircleAvatar(key: ValueKey('new-${notice.id}'), radius: 5, backgroundColor: theme.colorScheme.primary)
          : null,
      onTap: () => _open(context, place),
    );
  }

  void _open(BuildContext context, String? place) {
    if (!notice.isRead) markNoticesRead(ProviderScope.containerOf(context, listen: false), notice.id);
    if (place != null) context.push(place);
  }

  static String _inLanguage(bool isArabic, String? arabic, String english) =>
      isArabic && (arabic?.isNotEmpty ?? false) ? arabic! : english;

  /// The hour for today, the day too for anything older. The server writes UTC.
  static String _when(DateTime sentAt, bool isArabic) {
    final local = DateFormatter.apiUtcToLocal(sentAt);
    return DateFormat(DateFormatter.isToday(local) ? 'h:mm a' : 'd MMM, h:mm a', isArabic ? 'ar' : 'en').format(local);
  }

  static IconData _iconOf(Object? type) => switch (type) {
        'package_interest' => Icons.local_offer_outlined,
        'session_disputed' => Icons.rule,
        'trial_finished' => Icons.flag_outlined,
        'package_finished' => Icons.autorenew,
        'account_deleted' => Icons.person_off_outlined,
        'success_story_review' => Icons.auto_awesome_outlined,
        _ => Icons.notifications_outlined,
      };
}
