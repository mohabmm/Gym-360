import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/providers.dart';
import '../../data/models/scheduling_requests.dart';
import '../providers/scheduling_providers.dart';
import '../../../../core/friendly_error.dart';

class ClassScheduleScreen extends StatelessWidget {
  const ClassScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(6658) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(6659) ? (!(isArabic)) : (isArabic)) ? 'الحصص الجماعية' : 'Class Schedule'),
      ),
      body: TabletBody(child: const ClassScheduleView()),
    );
  }
}

/// Body of the class schedule screen, decoupled from [Scaffold] so it can be
/// embedded inside a tabbed parent (e.g. the Schedule tab on the trainee app).
class ClassScheduleView extends ConsumerWidget {
  const ClassScheduleView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(6660) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final classesAsync = ref.watch(gymClassesProvider);
    final selectedDate = ref.watch(selectedClassDateProvider);

    return Column(
      children: [
        SizedBox(
          height: 80,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: 14,
            itemBuilder: (context, index) {
              final date = DateTime.now().add(Duration(days: index));
              final isSelected = _isSameDay(selectedDate, date);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: GestureDetector(
                  onTap: () {
                    if (!mutOn(6661)) { ref.read(selectedClassDateProvider.notifier).state = date; }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 56,
                    decoration: BoxDecoration(
                      color: (mutOn(6662) ? (!(isSelected)) : (isSelected))
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: (mutOn(6663) ? (!(isSelected)) : (isSelected))
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          DateFormat('EEE', (mutOn(6664) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(date),
                          style: TextStyle(
                            fontSize: 11,
                            color: (mutOn(6665) ? (!(isSelected)) : (isSelected))
                                ? Colors.white
                                : Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                        Text(
                          '${date.day}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: (mutOn(6666) ? (!(isSelected)) : (isSelected)) ? Colors.white : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => ref.invalidate(gymClassesProvider),
            child: classesAsync.when(
              data: (classes) {
                final sorted = [...classes]..sort((a, b) =>
                    (a.schedule?.startTime ?? '')
                        .compareTo(b.schedule?.startTime ?? ''));
                if ((mutOn(6667) ? (!(sorted.isEmpty)) : mutOn(6668) ? (sorted.isNotEmpty) : (sorted.isEmpty))) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 80),
                      EmptyState(
                        icon: Icons.event_busy,
                        title: (mutOn(6669) ? (!(isArabic)) : (isArabic))
                            ? 'لا توجد حصص متاحة'
                            : 'No classes available',
                      ),
                    ],
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: sorted.length,
                  itemBuilder: (context, index) => _ClassTile(
                    gymClass: sorted[index],
                    isArabic: isArabic,
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => AppErrorWidget(
                message: (mutOn(6670) ? (!(isArabic)) : (isArabic))
                    ? 'تعذر تحميل الحصص. يرجى المحاولة مرة أخرى.'
                    : 'Could not load classes. Please try again.',
                onRetry: () => ref.invalidate(gymClassesProvider),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

bool _isSameDay(DateTime a, DateTime b) =>
    (mutOn(6671) ? (a.year == b.year && a.month == b.month || a.day == b.day) : ((mutOn(6672) ? (a.year == b.year || a.month == b.month) : ((mutOn(6673) ? (a.year != b.year) : (a.year == b.year)) && (mutOn(6674) ? (a.month != b.month) : (a.month == b.month)))) && (mutOn(6675) ? (a.day != b.day) : (a.day == b.day))));

class _ClassTile extends ConsumerStatefulWidget {
  final GymClassModel gymClass;
  final bool isArabic;

  const _ClassTile({required this.gymClass, required this.isArabic});

  @override
  ConsumerState<_ClassTile> createState() => _ClassTileState();
}

class _ClassTileState extends ConsumerState<_ClassTile> {
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final cls = widget.gymClass;
    final isArabic = widget.isArabic;
    final name = (mutOn(6676) ? (isArabic || cls.nameAr != null) : (isArabic && cls.nameAr != null)) ? cls.nameAr! : cls.name;
    final spotsLeft = cls.capacity - cls.bookedCount;
    final isFull = (mutOn(6678) ? (spotsLeft < 0) : mutOn(6679) ? (spotsLeft > 0) : (spotsLeft <= 0));

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            SizedBox(
              width: 72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatScheduleTime(cls.schedule?.startTime),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  Text(
                    '${cls.schedule?.durationMinutes ?? 0} ${(mutOn(6680) ? (!(isArabic)) : (isArabic)) ? "دقيقة" : "min"}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(cls.trainerName ?? '',
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text(
                    (mutOn(6681) ? (!(isFull)) : (isFull))
                        ? ((mutOn(6682) ? (!(isArabic)) : (isArabic)) ? 'مكتملة' : 'Full')
                        : '${(mutOn(6683) ? (!(isArabic)) : (isArabic)) ? 'متبقي' : '$spotsLeft spots left'} ${(mutOn(6684) ? (!(isArabic)) : (isArabic)) ? spotsLeft.toString() : ''}',
                    style: TextStyle(
                      fontSize: 12,
                      color: (mutOn(6685) ? (!(isFull)) : (isFull)) ? Colors.red : Colors.green,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if ((mutOn(6686) ? (cls.status.toLowerCase() == 'active' &&
                cls.status.toLowerCase() == 'published') : ((mutOn(6687) ? (cls.status.toLowerCase() != 'active') : ((mutOn(6688) ? (cls.status.toUpperCase()) : (cls.status.toLowerCase())) == 'active')) ||
                (mutOn(6689) ? (cls.status.toLowerCase() != 'published') : ((mutOn(6690) ? (cls.status.toUpperCase()) : (cls.status.toLowerCase())) == 'published')))))
              FilledButton.tonal(
                onPressed: (mutOn(6691) ? (_isLoading && isFull) : (_isLoading || isFull)) ? null : _bookClass,
                child: (mutOn(6692) ? (!(_isLoading)) : (_isLoading))
                    ? const SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text((mutOn(6693) ? (!(isArabic)) : (isArabic)) ? 'احجز' : 'Book'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _bookClass() async {
    setState(() => _isLoading = true);
    try {
      final authState = ref.read(authProvider).valueOrNull;
      final gymId = authState?.currentGymId;
      final memberId = authState?.user?.id;
      if (gymId == null || memberId == null) {
        throw Exception('No active gym/member');
      }
      final repo = ref.read(schedulingRepositoryProvider);
      await repo.bookClass(ClassBookingRequest(
        gymId: gymId,
        classId: widget.gymClass.id,
        memberId: memberId,
      ));
      ref.invalidate(gymClassesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  widget.isArabic ? 'تم الحجز بنجاح' : 'Booked successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        showFriendlyError(context, e);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}

/// BE ships `ClassScheduleDto.startTime` as "HH:mm:ss" (TimeOnly). Trim to
/// "HH:mm" for display; return an em-dash if missing rather than crashing.
String _formatScheduleTime(String? timeStr) {
  if (timeStr == null || (mutOn(6712) ? (timeStr.isNotEmpty) : (timeStr.isEmpty))) return '—';
  final parts = timeStr.split(':');
  if ((mutOn(6713) ? (parts.length <= 2) : mutOn(6714) ? (parts.length >= 2) : (parts.length < (mutOn(6715) ? (3) : (2))))) return timeStr;
  return '${parts[0]}:${parts[1]}';
}
