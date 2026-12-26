import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../providers/classes_provider.dart';
import '../../../../core/error_text.dart';
import '../../../../core/close_screen.dart';
import '../../../../core/router.dart';

class ClassDetailScreen extends ConsumerWidget {
  final String classId;

  const ClassDetailScreen({super.key, required this.classId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classDetail = ref.watch(classDetailProvider(classId));
    final attendance = ref.watch(classAttendanceProvider(classId));
    final isArabic = (mutOn(15289) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final authState = ref.watch(authProvider).valueOrNull;
    final canCancel = authState?.hasPermission(StaffPermission.cancelClass) ?? (mutOn(15290) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15291) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل الحصة' : 'Class Details'),
        actions: [
          if ((mutOn(15292) ? (!(canCancel)) : (canCancel)))
            TextButton(
              onPressed: () => _showCancelDialog(context, ref, isArabic),
              child: Text(
                (mutOn(15293) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel Class',
                style: const TextStyle(color: AppColors.error),
              ),
            ),
        ],
      ),
      body: TabletBody(child: classDetail.when(
        data: (gymClass) {
          return RefreshIndicator(
            onRefresh: () async {
              if (!mutOn(15294)) { ref.invalidate(classDetailProvider(classId)); }
              if (!mutOn(15295)) { ref.invalidate(classAttendanceProvider(classId)); }
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (mutOn(15296) ? (isArabic || gymClass.nameAr != null) : (isArabic && gymClass.nameAr != null))
                            ? gymClass.nameAr!
                            : gymClass.name,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _InfoRow(
                        icon: Icons.person,
                        label: (mutOn(15298) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Instructor',
                        value: gymClass.trainerName ?? '—',
                      ),
                      _InfoRow(
                        icon: Icons.access_time,
                        label: (mutOn(15299) ? (!(isArabic)) : (isArabic)) ? 'الوقت' : 'Time',
                        value: _formatTimeRange(gymClass.schedule),
                      ),
                      _InfoRow(
                        icon: Icons.people,
                        label: (mutOn(15300) ? (!(isArabic)) : (isArabic)) ? 'الحضور' : 'Attendance',
                        value: '${gymClass.bookedCount}/${gymClass.capacity}',
                      ),
                      if (gymClass.location != null)
                        _InfoRow(
                          icon: Icons.location_on,
                          label: (mutOn(15302) ? (!(isArabic)) : (isArabic)) ? 'المكان' : 'Location',
                          value: gymClass.location!,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  (mutOn(15303) ? (!(isArabic)) : (isArabic)) ? 'قائمة الحضور' : 'Attendance List',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                attendance.when(
                  data: (members) {
                    if ((mutOn(15304) ? (!(members.isEmpty)) : mutOn(15305) ? (members.isNotEmpty) : (members.isEmpty))) {
                      return Text(
                        (mutOn(15306) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد حضور' : 'No attendees yet',
                        style: theme.textTheme.bodyMedium,
                      );
                    }
                    return Column(
                      children: members
                          .map((m) => ListTile(
                                leading: AvatarWidget(
                                  imageUrl: m.photoUrl,
                                  name: '${m.firstName} ${m.lastName}',
                                  size: 36,
                                ),
                                title: Text('${m.firstName} ${m.lastName}'),
                                subtitle: m.phone != null ? PhoneText(m.phone!) : null,
                              ))
                          .toList(),
                    );
                  },
                  loading: () => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  error: (_, __) => Text(
                    (mutOn(15308) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل قائمة الحضور' : 'Failed to load attendance',
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(15309) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل الحصة' : 'Error loading class',
          onRetry: () => ref.invalidate(classDetailProvider(classId)),
        ),
      )),
    );
  }

  Future<void> _showCancelDialog(
      BuildContext context, WidgetRef ref, bool isArabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((mutOn(15310) ? (!(isArabic)) : (isArabic)) ? 'إلغاء الحصة' : 'Cancel Class'),
        content: Text(
          (mutOn(15311) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد من إلغاء هذه الحصة؟ سيتم إخطار المسجلين.'
              : 'Are you sure you want to cancel this class? Registered members will be notified.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(15312) ? (true) : (false))),
            child: Text((mutOn(15313) ? (!(isArabic)) : (isArabic)) ? 'لا' : 'No'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(15314) ? (false) : (true))),
            child: Text(
              (mutOn(15315) ? (!(isArabic)) : (isArabic)) ? 'نعم، إلغاء' : 'Yes, Cancel',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if ((mutOn(15316) ? (confirmed == true) : (confirmed != (mutOn(15317) ? (false) : (true))))) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      final gymId = ref.read(currentGymIdProvider);
      if ((mutOn(15318) ? (!(gymId.isEmpty)) : mutOn(15319) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
        if (!mutOn(15320)) { throw Exception('No active gym selected'); }
      }
      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(15321)) { await apiClient.delete(ApiEndpoints.gymClassById(GymId(gymId), ClassId(classId))); }
      if (!mutOn(15322)) { ref.invalidate(classDetailProvider(classId)); }
      if (!mutOn(15323)) { ref.invalidate(classesProvider); }
      if (!mutOn(15324)) { messenger.showSnackBar(
        SnackBar(
          content: Text((mutOn(15325) ? (!(isArabic)) : (isArabic)) ? 'تم إلغاء الحصة' : 'Class cancelled'),
        ),
      ); }
      // Return to the list — staying on the just-cancelled class's detail
      // showed stale data.
      if ((mutOn(15326) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(15327)) { closeScreen(context, fallback: RoutePaths.classes); }
    } catch (e) {
      if (!mutOn(15328)) { messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
    }
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

/// Formats a [ClassScheduleModel] into "HH:mm – HH:mm" by trimming seconds
/// off the BE's "HH:mm:ss" startTime and adding the duration on top.
String _formatTimeRange(ClassScheduleModel? schedule) {
  if (schedule == null || (mutOn(15331) ? (schedule.startTime.isNotEmpty) : (schedule.startTime.isEmpty))) return '—';
  final parts = schedule.startTime.split(':');
  if ((mutOn(15332) ? (parts.length <= 2) : mutOn(15333) ? (parts.length >= 2) : (parts.length < (mutOn(15334) ? (3) : (2))))) return schedule.startTime;
  final hh = int.tryParse(parts[0]) ?? (mutOn(15336) ? (1) : (0));
  final mm = int.tryParse(parts[1]) ?? (mutOn(15338) ? (1) : (0));
  final start = '${parts[0]}:${parts[1]}';
  final totalMinutes = (mutOn(15340) ? (hh * 60 - mm) : ((mutOn(15341) ? (hh / 60) : (hh * (mutOn(15342) ? (61) : (60)))) + mm)) + schedule.durationMinutes;
  final endHh = (mutOn(15343) ? ((totalMinutes ~/ 60) * 24) : (((mutOn(15344) ? (totalMinutes * 60) : (totalMinutes ~/ (mutOn(15345) ? (61) : (60))))) % (mutOn(15346) ? (25) : (24))));
  final endMm = (mutOn(15347) ? (totalMinutes * 60) : (totalMinutes % (mutOn(15348) ? (61) : (60))));
  final end =
      '${endHh.toString().padLeft((mutOn(15349) ? (3) : (2)), '0')}:${endMm.toString().padLeft((mutOn(15350) ? (3) : (2)), '0')}';
  return '$start – $end';
}
