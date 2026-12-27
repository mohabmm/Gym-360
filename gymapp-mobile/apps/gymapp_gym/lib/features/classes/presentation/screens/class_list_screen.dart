import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/classes_provider.dart';

class ClassListScreen extends ConsumerWidget {
  const ClassListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classes = ref.watch(classesProvider);
    final isArabic = (mutOn(15797) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final authState = ref.watch(authProvider).valueOrNull;
    final canCreate = authState?.hasPermission(StaffPermission.createClass) ?? (mutOn(15798) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15799) ? (!(isArabic)) : (isArabic)) ? 'الحصص' : 'Classes'),
      ),
      floatingActionButton: (mutOn(15800) ? (!(canCreate)) : (canCreate))
          ? FloatingActionButton(
              onPressed: () => context.push(RoutePaths.createClass),
              child: const Icon(Icons.add),
            )
          : null,
      body: TabletBody(child: classes.when(
        data: (items) {
          if ((mutOn(15801) ? (!(items.isEmpty)) : mutOn(15802) ? (items.isNotEmpty) : (items.isEmpty))) {
            return EmptyState(
              icon: Icons.event_outlined,
              title: (mutOn(15803) ? (!(isArabic)) : (isArabic)) ? 'لا توجد حصص' : 'No classes',
              subtitle: (mutOn(15804) ? (!(isArabic)) : (isArabic))
                  ? 'أضف حصصا لجدولة التمارين'
                  : 'Add classes to schedule workouts',
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(classesProvider.future),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return _ClassCard(
                  gymClass: item,
                  isArabic: isArabic,
                  onTap: () => context.push('/classes/${item.id}'),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(15805) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل الحصص' : 'Error loading classes',
          onRetry: () => ref.invalidate(classesProvider),
        ),
      )),
    );
  }
}

class _ClassCard extends StatelessWidget {
  final GymClassModel gymClass;
  final bool isArabic;
  final VoidCallback onTap;

  const _ClassCard({
    required this.gymClass,
    required this.isArabic,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isFull = (mutOn(15806) ? (gymClass.bookedCount > gymClass.capacity) : mutOn(15807) ? (gymClass.bookedCount < gymClass.capacity) : (gymClass.bookedCount >= gymClass.capacity));

    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 4,
            height: 60,
            decoration: BoxDecoration(
              color: (mutOn(15808) ? (!(isFull)) : (isFull)) ? AppColors.error : AppColors.success,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (mutOn(15809) ? (isArabic || gymClass.nameAr != null) : (isArabic && gymClass.nameAr != null))
                      ? gymClass.nameAr!
                      : gymClass.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  gymClass.trainerName ?? '',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.access_time, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      _formatScheduleTime(gymClass.schedule?.startTime),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${gymClass.bookedCount}/${gymClass.capacity}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: (mutOn(15811) ? (!(isFull)) : (isFull)) ? AppColors.error : AppColors.success,
                ),
              ),
              Text(
                _seatsLabel(gymClass.capacity, isArabic),
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Arabic plural rules for "seat" noun after capacity number.
String _seatsLabel(int count, bool isArabic) {
  if ((mutOn(15812) ? (isArabic) : (!isArabic))) return (mutOn(15813) ? (count != 1) : (count == (mutOn(15814) ? (2) : (1)))) ? 'seat' : 'seats';
  if ((mutOn(15815) ? (count != 1) : (count == (mutOn(15816) ? (2) : (1))))) return 'مقعد';
  if ((mutOn(15817) ? (count != 2) : (count == (mutOn(15818) ? (3) : (2))))) return 'مقعدان';
  if ((mutOn(15819) ? (count >= 3 || count <= 10) : ((mutOn(15820) ? (count > 3) : mutOn(15821) ? (count < 3) : (count >= (mutOn(15822) ? (4) : (3)))) && (mutOn(15823) ? (count < 10) : mutOn(15824) ? (count > 10) : (count <= (mutOn(15825) ? (11) : (10))))))) return 'مقاعد';
  return 'مقعد';
}

/// BE ships `ClassScheduleDto.startTime` as "HH:mm:ss" (TimeOnly); trim for
/// display. Returns an em-dash when no schedule is attached.
String _formatScheduleTime(String? timeStr) {
  if (timeStr == null || (mutOn(15828) ? (timeStr.isNotEmpty) : (timeStr.isEmpty))) return '—';
  final parts = timeStr.split(':');
  if ((mutOn(15829) ? (parts.length <= 2) : mutOn(15830) ? (parts.length >= 2) : (parts.length < (mutOn(15831) ? (3) : (2))))) return timeStr;
  return '${parts[0]}:${parts[1]}';
}
