import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/announcements_provider.dart';

/// Localizes the BE AnnouncementCategory enum (General/Schedule/Offer/
/// Maintenance) for the Arabic-first list. Previously the list rendered the
/// raw enum string ("General"), leaking English into the Arabic UI.
String _categoryLabel(String? category, bool isArabic) {
  switch ((mutOn(15084) ? ((category ?? 'general').toUpperCase()) : (((mutOn(15085) ? (('general')) : (category ?? 'general'))).toLowerCase()))) {
    case 'schedule':
      return (mutOn(15086) ? (!(isArabic)) : (isArabic)) ? 'الجدول' : 'Schedule';
    case 'offer':
      return (mutOn(15087) ? (!(isArabic)) : (isArabic)) ? 'عرض' : 'Offer';
    case 'maintenance':
      return (mutOn(15088) ? (!(isArabic)) : (isArabic)) ? 'صيانة' : 'Maintenance';
    case 'general':
    default:
      return (mutOn(15089) ? (!(isArabic)) : (isArabic)) ? 'عام' : 'General';
  }
}

class AnnouncementListScreen extends ConsumerWidget {
  const AnnouncementListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final announcements = ref.watch(announcementsProvider);
    final isArabic = (mutOn(15090) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    // Receptionists read announcements but may not post them (the API answers 403).
    final canCreate =
        ref.watch(authProvider).valueOrNull?.hasPermission(StaffPermission.createAnnouncement) ?? (mutOn(15091) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15092) ? (!(isArabic)) : (isArabic)) ? 'الإعلانات' : 'Announcements'),
      ),
      floatingActionButton: (mutOn(15093) ? (!(canCreate)) : (canCreate))
          ? FloatingActionButton(
              onPressed: () => context.push(RoutePaths.createAnnouncement),
              child: const Icon(Icons.add),
            )
          : null,
      body: TabletBody(child: announcements.when(
        data: (items) {
          if ((mutOn(15094) ? (!(items.isEmpty)) : mutOn(15095) ? (items.isNotEmpty) : (items.isEmpty))) {
            return EmptyState(
              icon: Icons.campaign_outlined,
              title: (mutOn(15096) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد إعلانات' : 'No announcements',
              subtitle: (mutOn(15097) ? (canCreate) : (!canCreate))
                  ? null
                  : (mutOn(15098) ? (!(isArabic)) : (isArabic))
                      ? 'أضف اعلانا جديدا للبدء'
                      : 'Create a new announcement to get started',
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(announcementsProvider.future),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return AppCard(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _categoryLabel(item.category, isArabic),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            item.createdAt != null
                                ? DateFormatter.formatShort(item.createdAt!)
                                : '',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.content,
                        style: theme.textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(15100) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل الإعلانات' : 'Error loading announcements',
          onRetry: () => ref.invalidate(announcementsProvider),
        ),
      )),
    );
  }
}
