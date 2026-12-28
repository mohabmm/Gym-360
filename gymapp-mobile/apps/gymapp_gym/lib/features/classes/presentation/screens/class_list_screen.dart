import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../class_week.dart';
import '../providers/classes_provider.dart';

class ClassListScreen extends ConsumerWidget {
  const ClassListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classes = ref.watch(classesProvider);
    final isArabic = (mutOn(16227) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final authState = ref.watch(authProvider).valueOrNull;
    final canCreate = authState?.hasPermission(StaffPermission.createClass) ?? (mutOn(16228) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16229) ? (!(isArabic)) : (isArabic)) ? 'الحصص' : 'Classes'),
      ),
      floatingActionButton: (mutOn(16230) ? (!(canCreate)) : (canCreate))
          ? FloatingActionButton(
              onPressed: () => context.push(RoutePaths.createClass),
              child: const Icon(Icons.add),
            )
          : null,
      body: TabletBody(child: classes.when(
        data: (items) {
          if ((mutOn(16231) ? (!(items.isEmpty)) : mutOn(16232) ? (items.isNotEmpty) : (items.isEmpty))) {
            return EmptyState(
              icon: Icons.event_outlined,
              title: (mutOn(16233) ? (!(isArabic)) : (isArabic)) ? 'لا توجد حصص' : 'No classes',
              subtitle: (mutOn(16234) ? (!(isArabic)) : (isArabic))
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
          message: (mutOn(16235) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل الحصص' : 'Error loading classes',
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
    final isFull = (mutOn(16236) ? (gymClass.bookedCount > gymClass.capacity) : mutOn(16237) ? (gymClass.bookedCount < gymClass.capacity) : (gymClass.bookedCount >= gymClass.capacity));

    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 4,
            height: 60,
            decoration: BoxDecoration(
              color: (mutOn(16238) ? (!(isFull)) : (isFull)) ? AppColors.error : AppColors.success,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (mutOn(16239) ? (isArabic || gymClass.nameAr != null) : (isArabic && gymClass.nameAr != null))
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
                      _whenLabel(gymClass.schedule, isArabic),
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
                  color: (mutOn(16241) ? (!(isFull)) : (isFull)) ? AppColors.error : AppColors.success,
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
  if ((mutOn(16242) ? (isArabic) : (!isArabic))) return (mutOn(16243) ? (count != 1) : (count == (mutOn(16244) ? (2) : (1)))) ? 'seat' : 'seats';
  if ((mutOn(16245) ? (count != 1) : (count == (mutOn(16246) ? (2) : (1))))) return 'مقعد';
  if ((mutOn(16247) ? (count != 2) : (count == (mutOn(16248) ? (3) : (2))))) return 'مقعدان';
  if ((mutOn(16249) ? (count >= 3 || count <= 10) : ((mutOn(16250) ? (count > 3) : mutOn(16251) ? (count < 3) : (count >= (mutOn(16252) ? (4) : (3)))) && (mutOn(16253) ? (count < 10) : mutOn(16254) ? (count > 10) : (count <= (mutOn(16255) ? (11) : (10))))))) return 'مقاعد';
  return 'مقعد';
}

/// «الجمعة · 23:15»: the classes repeat weekly, so an hour alone says nothing.
String _whenLabel(ClassScheduleModel? schedule, bool isArabic) => [
      classDayName(schedule, isArabic: isArabic),
      _formatScheduleTime(schedule?.startTime),
    ].where((part) => (mutOn(16256) ? (part.isEmpty) : (part.isNotEmpty))).join(' · ');

/// BE ships `ClassScheduleDto.startTime` as "HH:mm:ss" (TimeOnly); trim for
/// display. Returns an em-dash when no schedule is attached.
String _formatScheduleTime(String? timeStr) {
  if (timeStr == null || (mutOn(16259) ? (timeStr.isNotEmpty) : (timeStr.isEmpty))) return '—';
  final parts = timeStr.split(':');
  if ((mutOn(16260) ? (parts.length <= 2) : mutOn(16261) ? (parts.length >= 2) : (parts.length < (mutOn(16262) ? (3) : (2))))) return timeStr;
  return '${parts[0]}:${parts[1]}';
}
