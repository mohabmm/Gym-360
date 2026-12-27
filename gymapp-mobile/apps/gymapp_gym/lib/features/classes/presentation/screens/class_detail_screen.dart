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
    final isArabic = (mutOn(15733) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final authState = ref.watch(authProvider).valueOrNull;
    final canCancel = authState?.hasPermission(StaffPermission.cancelClass) ?? (mutOn(15734) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15735) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل الحصة' : 'Class Details'),
        actions: [
          if ((mutOn(15736) ? (!(canCancel)) : (canCancel)))
            TextButton(
              onPressed: () => _showCancelDialog(context, ref, isArabic),
              child: Text(
                (mutOn(15737) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel Class',
                style: const TextStyle(color: AppColors.error),
              ),
            ),
        ],
      ),
      body: TabletBody(child: classDetail.when(
        data: (gymClass) {
          return RefreshIndicator(
            onRefresh: () async {
              if (!mutOn(15738)) { ref.invalidate(classDetailProvider(classId)); }
              if (!mutOn(15739)) { ref.invalidate(classAttendanceProvider(classId)); }
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (mutOn(15740) ? (isArabic || gymClass.nameAr != null) : (isArabic && gymClass.nameAr != null))
                            ? gymClass.nameAr!
                            : gymClass.name,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _InfoRow(
                        icon: Icons.person,
                        label: (mutOn(15742) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Instructor',
                        value: gymClass.trainerName ?? '—',
                      ),
                      _InfoRow(
                        icon: Icons.access_time,
                        label: (mutOn(15743) ? (!(isArabic)) : (isArabic)) ? 'الوقت' : 'Time',
                        value: _formatTimeRange(gymClass.schedule),
                      ),
                      _InfoRow(
                        icon: Icons.people,
                        label: (mutOn(15744) ? (!(isArabic)) : (isArabic)) ? 'الحضور' : 'Attendance',
                        value: '${gymClass.bookedCount}/${gymClass.capacity}',
                      ),
                      if (gymClass.location != null)
                        _InfoRow(
                          icon: Icons.location_on,
                          label: (mutOn(15746) ? (!(isArabic)) : (isArabic)) ? 'المكان' : 'Location',
                          value: gymClass.location!,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  (mutOn(15747) ? (!(isArabic)) : (isArabic)) ? 'قائمة الحضور' : 'Attendance List',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                attendance.when(
                  data: (members) {
                    if ((mutOn(15748) ? (!(members.isEmpty)) : mutOn(15749) ? (members.isNotEmpty) : (members.isEmpty))) {
                      return Text(
                        (mutOn(15750) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد حضور' : 'No attendees yet',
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
                    (mutOn(15752) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل قائمة الحضور' : 'Failed to load attendance',
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(15753) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل الحصة' : 'Error loading class',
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
        title: Text((mutOn(15754) ? (!(isArabic)) : (isArabic)) ? 'إلغاء الحصة' : 'Cancel Class'),
        content: Text(
          (mutOn(15755) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد من إلغاء هذه الحصة؟ سيتم إخطار المسجلين.'
              : 'Are you sure you want to cancel this class? Registered members will be notified.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(15756) ? (true) : (false))),
            child: Text((mutOn(15757) ? (!(isArabic)) : (isArabic)) ? 'لا' : 'No'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(15758) ? (false) : (true))),
            child: Text(
              (mutOn(15759) ? (!(isArabic)) : (isArabic)) ? 'نعم، إلغاء' : 'Yes, Cancel',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if ((mutOn(15760) ? (confirmed != true && !context.mounted) : ((mutOn(15761) ? (confirmed == true) : (confirmed != (mutOn(15762) ? (false) : (true)))) || (mutOn(15763) ? (context.mounted) : (!context.mounted))))) return;

    // The page may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final gymId = ref.read(currentGymIdProvider);
      if ((mutOn(15764) ? (!(gymId.isEmpty)) : mutOn(15765) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
        if (!mutOn(15766)) { throw Exception('No active gym selected'); }
      }
      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(15767)) { await apiClient.delete(ApiEndpoints.gymClassById(GymId(gymId), ClassId(classId))); }
      if (!mutOn(15768)) { container.invalidate(classDetailProvider(classId)); }
      if (!mutOn(15769)) { container.invalidate(classesProvider); }
      if (!mutOn(15770)) { messenger.showSnackBar(
        SnackBar(
          content: Text((mutOn(15771) ? (!(isArabic)) : (isArabic)) ? 'تم إلغاء الحصة' : 'Class cancelled'),
        ),
      ); }
      // Return to the list — staying on the just-cancelled class's detail
      // showed stale data.
      if ((mutOn(15772) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(15773)) { closeScreen(context, fallback: RoutePaths.classes); }
    } catch (e) {
      if (!mutOn(15774)) { messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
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
  if (schedule == null || (mutOn(15777) ? (schedule.startTime.isNotEmpty) : (schedule.startTime.isEmpty))) return '—';
  final parts = schedule.startTime.split(':');
  if ((mutOn(15778) ? (parts.length <= 2) : mutOn(15779) ? (parts.length >= 2) : (parts.length < (mutOn(15780) ? (3) : (2))))) return schedule.startTime;
  final hh = int.tryParse(parts[0]) ?? (mutOn(15782) ? (1) : (0));
  final mm = int.tryParse(parts[1]) ?? (mutOn(15784) ? (1) : (0));
  final start = '${parts[0]}:${parts[1]}';
  final totalMinutes = (mutOn(15786) ? (hh * 60 - mm) : ((mutOn(15787) ? (hh / 60) : (hh * (mutOn(15788) ? (61) : (60)))) + mm)) + schedule.durationMinutes;
  final endHh = (mutOn(15789) ? ((totalMinutes ~/ 60) * 24) : (((mutOn(15790) ? (totalMinutes * 60) : (totalMinutes ~/ (mutOn(15791) ? (61) : (60))))) % (mutOn(15792) ? (25) : (24))));
  final endMm = (mutOn(15793) ? (totalMinutes * 60) : (totalMinutes % (mutOn(15794) ? (61) : (60))));
  final end =
      '${endHh.toString().padLeft((mutOn(15795) ? (3) : (2)), '0')}:${endMm.toString().padLeft((mutOn(15796) ? (3) : (2)), '0')}';
  return '$start – $end';
}
