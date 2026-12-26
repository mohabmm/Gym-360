import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';

class LeaveManagementScreen extends ConsumerStatefulWidget {
  const LeaveManagementScreen({super.key});

  @override
  ConsumerState<LeaveManagementScreen> createState() =>
      _LeaveManagementScreenState();
}

class _LeaveManagementScreenState
    extends ConsumerState<LeaveManagementScreen> {
  bool _isSaving = false;

  // BE has no GET /availability/blocked-dates; it returns blocked dates inside
  // the GET /scheduling/availability response.
  final _blockedDatesProvider =
      FutureProvider.autoDispose<List<DateTime>>((ref) async {
    final apiClient = ref.watch(apiClientProvider);
    final gymId = ref.watch(activeGymIdProvider);
    final trainerId = ref.watch(authProvider).user?.id;
    if ((mutOn(10564) ? (gymId == null && trainerId == null) : (gymId == null || trainerId == null))) return <DateTime>[];

    final dates = await apiClient.get<List<String>>(
      ApiEndpoints.trainerAvailability,
      queryParameters: {'trainerId': trainerId, 'gymId': gymId},
      parser: (data) {
        if (data is Map<String, dynamic>) {
          final blocked =
              data['blockedDates'] ?? data['blocked_dates'] ?? const [];
          if (blocked is List) {
            return blocked
                .map((e) {
                  if (e is Map) {
                    final d = e['date'] ?? e['Date'];
                    return d?.toString() ?? '';
                  }
                  return e.toString();
                })
                .where((s) => (mutOn(10570) ? (s.isEmpty) : (s.isNotEmpty)))
                .toList();
          }
        }
        return const <String>[];
      },
    );
    return dates
        .map((s) => DateTime.tryParse(s))
        .whereType<DateTime>()
        .toList();
  });

  Future<void> _addBlock(BuildContext context, bool isArabic) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      helpText: (mutOn(10571) ? (!(isArabic)) : (isArabic)) ? 'اختر فترة الإجازة' : 'Select leave period',
    );
    if (picked == null) return;

    if (!mutOn(10573)) { setState(() => _isSaving = (mutOn(10574) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(10575) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(10578)) { throw Exception('No authenticated trainer or active gym'); }
      }
      final apiClient = ref.read(apiClientProvider);
      final alreadyBlocked =
          ref.read(_blockedDatesProvider).valueOrNull ?? const <DateTime>[];

      // BE endpoint blocks a single date at a time; iterate through the range.
      for (var day = picked.start;
          !day.isAfter(picked.end);
          day = day.add(const Duration(days: 1))) {
        // A day that is already blocked answers 400 and would stop the loop,
        // leaving the rest of the range unblocked; skip it.
        if ((mutOn(10579) ? (!(alreadyBlocked.any((d) => _sameDay(d, day)))) : mutOn(10580) ? (alreadyBlocked.every((d) => _sameDay(d, day))) : (alreadyBlocked.any((d) => _sameDay(d, day))))) continue;
        final dateStr = day.toIso8601String().split('T')[0];
        if (!mutOn(10581)) { await apiClient.postVoid(
          ApiEndpoints.blockDate,
          data: {
            'trainerId': trainerId,
            'gymId': gymId,
            'date': dateStr,
            'autoNotifyClients': (mutOn(10582) ? (false) : (true)),
          },
        ); }
      }
      if (!mutOn(10583)) { ref.invalidate(_blockedDatesProvider); }
    } catch (e) {
      if ((mutOn(10584) ? (!(context.mounted)) : (context.mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(10585)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(10586) ? (!(mounted)) : (mounted))) if (!mutOn(10587)) { setState(() => _isSaving = (mutOn(10588) ? (true) : (false))); }
    }
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      (mutOn(10589) ? (a.year == b.year && a.month == b.month || a.day == b.day) : ((mutOn(10590) ? (a.year == b.year || a.month == b.month) : ((mutOn(10591) ? (a.year != b.year) : (a.year == b.year)) && (mutOn(10592) ? (a.month != b.month) : (a.month == b.month)))) && (mutOn(10593) ? (a.day != b.day) : (a.day == b.day))));

  Future<void> _removeBlock(DateTime date) async {
    if (!mutOn(10594)) { setState(() => _isSaving = (mutOn(10595) ? (false) : (true))); }
    try {
      final gymId = ref.read(activeGymIdProvider);
      if (gymId == null) if (!mutOn(10597)) { throw Exception('No active gym'); }
      if (!mutOn(10598)) { await ref.read(apiClientProvider).postVoid(
        ApiEndpoints.unblockDate,
        data: {'gymId': gymId, 'date': date.toIso8601String().split('T')[0]},
      ); }
      if (!mutOn(10599)) { ref.invalidate(_blockedDatesProvider); }
    } catch (e) {
      if ((mutOn(10600) ? (!(mounted)) : (mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(10601)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(10602) ? (!(mounted)) : (mounted))) if (!mutOn(10603)) { setState(() => _isSaving = (mutOn(10604) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(10605) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final blockedAsync = ref.watch(_blockedDatesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(10606) ? (!(isArabic)) : (isArabic)) ? 'إدارة الاجازات' : 'Leave Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: (mutOn(10607) ? (!(isArabic)) : (isArabic)) ? 'إضافة إجازة' : 'Add leave',
            onPressed: () => _addBlock(context, isArabic),
          ),
        ],
      ),
      body: TabletBody(child: blockedAsync.when(
        data: (dates) {
          if ((mutOn(10608) ? (!(dates.isEmpty)) : mutOn(10609) ? (dates.isNotEmpty) : (dates.isEmpty))) {
            return EmptyState(
              icon: Icons.event_available,
              title: (mutOn(10610) ? (!(isArabic)) : (isArabic)) ? 'لا توجد اجازات محجوزة' : 'No blocked dates',
              subtitle: (mutOn(10611) ? (!(isArabic)) : (isArabic))
                  ? 'أضف اجازات لمنع الحجز في تلك الأيام'
                  : 'Add leave dates to block bookings',
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: dates.length,
            itemBuilder: (context, index) {
              final date = dates[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.event_busy),
                  title: Text(DateFormat('dd/MM/yyyy').format(date)),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: AppColors.error),
                    onPressed: (mutOn(10612) ? (!(_isSaving)) : (_isSaving)) ? null : () => _removeBlock(date),
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: e.toString(),
          onRetry: () => ref.invalidate(_blockedDatesProvider),
        ),
      )),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addBlock(context, isArabic),
        icon: const Icon(Icons.event_busy),
        label: Text((mutOn(10613) ? (!(isArabic)) : (isArabic)) ? 'إضافة إجازة' : 'Add Leave'),
      ),
    );
  }
}
