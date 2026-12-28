import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../class_week.dart';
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
    final isArabic = (mutOn(16161) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);
    final authState = ref.watch(authProvider).valueOrNull;
    final canCancel = authState?.hasPermission(StaffPermission.cancelClass) ?? (mutOn(16162) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(16163) ? (!(isArabic)) : (isArabic)) ? 'تفاصيل الحصة' : 'Class Details'),
        actions: [
          if ((mutOn(16164) ? (!(canCancel)) : (canCancel)))
            TextButton(
              onPressed: () => _showCancelDialog(context, ref, isArabic),
              child: Text(
                (mutOn(16165) ? (!(isArabic)) : (isArabic)) ? 'إلغاء' : 'Cancel Class',
                style: const TextStyle(color: AppColors.error),
              ),
            ),
        ],
      ),
      body: TabletBody(child: classDetail.when(
        data: (gymClass) {
          return RefreshIndicator(
            onRefresh: () async {
              if (!mutOn(16166)) { ref.invalidate(classDetailProvider(classId)); }
              if (!mutOn(16167)) { ref.invalidate(classAttendanceProvider(classId)); }
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (mutOn(16168) ? (isArabic || gymClass.nameAr != null) : (isArabic && gymClass.nameAr != null))
                            ? gymClass.nameAr!
                            : gymClass.name,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _InfoRow(
                        icon: Icons.person,
                        label: (mutOn(16170) ? (!(isArabic)) : (isArabic)) ? 'المدرب' : 'Instructor',
                        value: gymClass.trainerName ?? '—',
                      ),
                      if (classDayName(gymClass.schedule, isArabic: isArabic) case final day when (mutOn(16171) ? (day.isEmpty) : (day.isNotEmpty)))
                        _InfoRow(icon: Icons.event_repeat, label: (mutOn(16172) ? (!(isArabic)) : (isArabic)) ? 'كل أسبوع يوم' : 'Every', value: day),
                      _InfoRow(
                        icon: Icons.access_time,
                        label: (mutOn(16173) ? (!(isArabic)) : (isArabic)) ? 'الوقت' : 'Time',
                        value: _formatTimeRange(gymClass.schedule),
                      ),
                      _InfoRow(
                        icon: Icons.people,
                        label: (mutOn(16174) ? (!(isArabic)) : (isArabic)) ? 'الحضور' : 'Attendance',
                        value: '${gymClass.bookedCount}/${gymClass.capacity}',
                      ),
                      if (gymClass.location != null)
                        _InfoRow(
                          icon: Icons.location_on,
                          label: (mutOn(16176) ? (!(isArabic)) : (isArabic)) ? 'المكان' : 'Location',
                          value: gymClass.location!,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  (mutOn(16177) ? (!(isArabic)) : (isArabic)) ? 'قائمة الحضور' : 'Attendance List',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                attendance.when(
                  data: (members) {
                    if ((mutOn(16178) ? (!(members.isEmpty)) : mutOn(16179) ? (members.isNotEmpty) : (members.isEmpty))) {
                      return Text(
                        (mutOn(16180) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد حضور' : 'No attendees yet',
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
                    (mutOn(16182) ? (!(isArabic)) : (isArabic)) ? 'تعذر تحميل قائمة الحضور' : 'Failed to load attendance',
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(16183) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل الحصة' : 'Error loading class',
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
        title: Text((mutOn(16184) ? (!(isArabic)) : (isArabic)) ? 'إلغاء الحصة' : 'Cancel Class'),
        content: Text(
          (mutOn(16185) ? (!(isArabic)) : (isArabic))
              ? 'هل أنت متأكد من إلغاء هذه الحصة؟ سيتم إخطار المسجلين.'
              : 'Are you sure you want to cancel this class? Registered members will be notified.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16186) ? (true) : (false))),
            child: Text((mutOn(16187) ? (!(isArabic)) : (isArabic)) ? 'لا' : 'No'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop((mutOn(16188) ? (false) : (true))),
            child: Text(
              (mutOn(16189) ? (!(isArabic)) : (isArabic)) ? 'نعم، إلغاء' : 'Yes, Cancel',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if ((mutOn(16190) ? (confirmed != true && !context.mounted) : ((mutOn(16191) ? (confirmed == true) : (confirmed != (mutOn(16192) ? (false) : (true)))) || (mutOn(16193) ? (context.mounted) : (!context.mounted))))) return;

    // The page may be closed before the answer; its ref throws then, the container does not.
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final gymId = ref.read(currentGymIdProvider);
      if ((mutOn(16194) ? (!(gymId.isEmpty)) : mutOn(16195) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
        if (!mutOn(16196)) { throw Exception('No active gym selected'); }
      }
      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(16197)) { await apiClient.delete(ApiEndpoints.gymClassById(GymId(gymId), ClassId(classId))); }
      if (!mutOn(16198)) { container.invalidate(classDetailProvider(classId)); }
      if (!mutOn(16199)) { container.invalidate(classesProvider); }
      if (!mutOn(16200)) { messenger.showSnackBar(
        SnackBar(
          content: Text((mutOn(16201) ? (!(isArabic)) : (isArabic)) ? 'تم إلغاء الحصة' : 'Class cancelled'),
        ),
      ); }
      // Return to the list — staying on the just-cancelled class's detail
      // showed stale data.
      if ((mutOn(16202) ? (!(context.mounted)) : (context.mounted))) if (!mutOn(16203)) { closeScreen(context, fallback: RoutePaths.classes); }
    } catch (e) {
      if (!mutOn(16204)) { messenger.showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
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
  if (schedule == null || (mutOn(16207) ? (schedule.startTime.isNotEmpty) : (schedule.startTime.isEmpty))) return '—';
  final parts = schedule.startTime.split(':');
  if ((mutOn(16208) ? (parts.length <= 2) : mutOn(16209) ? (parts.length >= 2) : (parts.length < (mutOn(16210) ? (3) : (2))))) return schedule.startTime;
  final hh = int.tryParse(parts[0]) ?? (mutOn(16212) ? (1) : (0));
  final mm = int.tryParse(parts[1]) ?? (mutOn(16214) ? (1) : (0));
  final start = '${parts[0]}:${parts[1]}';
  final totalMinutes = (mutOn(16216) ? (hh * 60 - mm) : ((mutOn(16217) ? (hh / 60) : (hh * (mutOn(16218) ? (61) : (60)))) + mm)) + schedule.durationMinutes;
  final endHh = (mutOn(16219) ? ((totalMinutes ~/ 60) * 24) : (((mutOn(16220) ? (totalMinutes * 60) : (totalMinutes ~/ (mutOn(16221) ? (61) : (60))))) % (mutOn(16222) ? (25) : (24))));
  final endMm = (mutOn(16223) ? (totalMinutes * 60) : (totalMinutes % (mutOn(16224) ? (61) : (60))));
  final end =
      '${endHh.toString().padLeft((mutOn(16225) ? (3) : (2)), '0')}:${endMm.toString().padLeft((mutOn(16226) ? (3) : (2)), '0')}';
  return '$start – $end';
}
