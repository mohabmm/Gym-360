import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router.dart';
import '../data/notices.dart';

/// The bell on the home page, with how many notices were not opened yet.
class NoticesBell extends ConsumerWidget {
  const NoticesBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final count = ref.watch(unreadNoticesProvider).valueOrNull ?? 0;
    return IconButton(
      key: const ValueKey('notices-bell'),
      tooltip: isArabic ? 'الإشعارات' : 'Notifications',
      onPressed: () => context.push(RoutePaths.notices),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}
