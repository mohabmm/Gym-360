import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/load_failed.dart';
import '../../../../core/friendly_error.dart';
import '../../../../core/last_data.dart';
import '../providers/communication_providers.dart';

/// The server's announcement categories, which it sends in English.
const _categoriesAr = {'general': 'عام', 'schedule': 'الجدول', 'offer': 'عرض', 'maintenance': 'صيانة'};

class AnnouncementsScreen extends ConsumerWidget {
  const AnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final announcementsAsync = ref.watch(announcementsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'الإعلانات' : 'Announcements'),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(announcementsProvider),
        child: announcementsAsync.when(
          skipError: ref.watch(keepLastDataProvider),
          data: (announcements) {
            if (announcements.isEmpty) {
              return EmptyState(
                icon: Icons.campaign_outlined,
                title:
                    isArabic ? 'لا توجد إعلانات' : 'No announcements',
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: announcements.length,
              itemBuilder: (context, index) => _AnnouncementCard(
                announcement: announcements[index],
                isArabic: isArabic,
              ),
            );
          },
          loading: () =>
              const Center(child: CircularProgressIndicator()),
          error: (e, _) => LoadFailed(
            message: friendlyError(e, isArabic: isArabic),
            onRetry: () => ref.invalidate(announcementsProvider),
          ),
        ),
      )),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final AnnouncementModel announcement;
  final bool isArabic;

  const _AnnouncementCard(
      {required this.announcement, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final title = isArabic && announcement.titleAr != null
        ? announcement.titleAr!
        : announcement.title;
    final content = isArabic && announcement.contentAr != null
        ? announcement.contentAr!
        : announcement.content;

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (announcement.imageUrl != null)
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(12)),
              child: Image.network(
                announcement.imageUrl!,
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isArabic
                            ? _categoriesAr[announcement.category.toLowerCase()] ?? announcement.category
                            : announcement.category,
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context)
                              .colorScheme
                              .onPrimaryContainer,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (announcement.publishedAt != null)
                      Text(
                        DateFormat(isArabic ? 'dd/MM/yyyy' : 'MMM dd')
                            .format(announcement.publishedAt!.toLocal()),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  content,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
