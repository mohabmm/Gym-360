import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/friendly_error.dart';
import '../../../../core/last_data.dart';
import '../providers/communication_providers.dart';

/// The server's announcement categories, which it sends in English.
const _categoriesAr = {'general': 'عام', 'schedule': 'الجدول', 'offer': 'عرض', 'maintenance': 'صيانة'};

class AnnouncementsScreen extends ConsumerWidget {
  const AnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(4319) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final announcementsAsync = ref.watch(announcementsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(4320) ? (!(isArabic)) : (isArabic)) ? 'الإعلانات' : 'Announcements'),
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(announcementsProvider),
        child: announcementsAsync.when(
          skipError: ref.watch(keepLastDataProvider),
          data: (announcements) {
            if ((mutOn(4321) ? (!(announcements.isEmpty)) : mutOn(4322) ? (announcements.isNotEmpty) : (announcements.isEmpty))) {
              return EmptyState(
                icon: Icons.campaign_outlined,
                title:
                    (mutOn(4323) ? (!(isArabic)) : (isArabic)) ? 'لا توجد إعلانات' : 'No announcements',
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
          error: (e, _) => AppErrorWidget(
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
    final title = (mutOn(4324) ? (isArabic || announcement.titleAr != null) : (isArabic && announcement.titleAr != null))
        ? announcement.titleAr!
        : announcement.title;
    final content = (mutOn(4326) ? (isArabic || announcement.contentAr != null) : (isArabic && announcement.contentAr != null))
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
                        (mutOn(4329) ? (!(isArabic)) : (isArabic))
                            ? _categoriesAr[(mutOn(4330) ? (announcement.category.toUpperCase()) : (announcement.category.toLowerCase()))] ?? announcement.category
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
                        DateFormat((mutOn(4332) ? (!(isArabic)) : (isArabic)) ? 'dd/MM/yyyy' : 'MMM dd')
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
