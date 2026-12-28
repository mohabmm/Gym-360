import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/router.dart';
import '../providers/checkin_provider.dart';

class CheckInLogScreen extends ConsumerWidget {
  const CheckInLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(checkInLogProvider);
    final day = ref.watch(checkInLogDayProvider);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);

    // The day is read again with the list, so the two always agree (also after midnight).
    Future<void> reload() {
      ref.invalidate(checkInLogDayProvider);
      return ref.refresh(checkInLogProvider.future);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'سجل الحضور' : 'Check-in Log'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: isArabic ? 'وضع الكيوسك' : 'Kiosk Mode',
            onPressed: () => context.go(RoutePaths.kiosk),
          ),
          IconButton(
            icon: const Icon(Icons.edit_note),
            tooltip: isArabic ? 'تسجيل يدوي' : 'Manual Check-in',
            onPressed: () => context.push(RoutePaths.manualCheckIn),
          ),
        ],
      ),
      body: TabletBody(child: logs.when(
        data: (items) {
          final dayLine = _DayLine(day: day, isArabic: isArabic);
          if (items.isEmpty) {
            return Column(children: [
              dayLine,
              Expanded(
                child: EmptyState(
                  icon: Icons.login_outlined,
                  title: isArabic ? 'لا يوجد حضور اليوم' : 'No check-ins today',
                ),
              ),
            ]);
          }
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length + 1,
              itemBuilder: (context, row) {
                if (row == 0) return dayLine;
                final item = items[row - 1];
                return AppCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AvatarWidget(
                      imageUrl: item.memberPhotoUrl,
                      name: item.memberName,
                      size: 40,
                    ),
                    title: Text(
                      item.memberName,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Builder(builder: (context) {
                      // BE CheckInMethod enum is PascalCase (QR / MemberNumber /
                      // Manual). The old `item.method == 'qr'` never matched, so
                      // every check-in (incl. QR) rendered as Manual.
                      final method = item.method
                          .toLowerCase()
                          .replaceAll(RegExp(r'[\s_\-]'), '');
                      final IconData icon;
                      final String label;
                      switch (method) {
                        case 'qr':
                          icon = Icons.qr_code;
                          label = 'QR';
                          break;
                        case 'membernumber':
                          icon = Icons.badge_outlined;
                          label = isArabic ? 'رقم العضو' : 'Member number';
                          break;
                        default:
                          icon = Icons.keyboard;
                          label = isArabic ? 'يدوي' : 'Manual';
                      }
                      return Row(
                        children: [
                          Icon(icon, size: 12),
                          const SizedBox(width: 4),
                          Text(label, style: theme.textTheme.labelSmall),
                        ],
                      );
                    }),
                    trailing: Text(
                      DateFormatter.formatTime(
                          DateFormatter.apiUtcToLocal(item.checkedInAt),
                          locale: isArabic ? 'ar' : 'en'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: isArabic ? 'خطأ في تحميل السجل' : 'Error loading log',
          onRetry: reload,
        ),
      )),
    );
  }
}

/// Names the day the list is for («حضور اليوم · السبت 26 ديسمبر»): the rows show only a time.
class _DayLine extends StatelessWidget {
  final DateTime day;
  final bool isArabic;

  const _DayLine({required this.day, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final date = DateFormat('EEEE d MMMM', (mutOn(16107) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(day);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, end: 4, bottom: 8),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          (mutOn(16108) ? (!(isArabic)) : (isArabic)) ? 'حضور اليوم · $date' : "Today's check-ins · $date",
          key: const ValueKey('check-in-log-day'),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
