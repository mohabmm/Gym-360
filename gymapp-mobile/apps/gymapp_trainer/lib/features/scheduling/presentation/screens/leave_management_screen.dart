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
    if ((mutOn(10607) ? (gymId == null && trainerId == null) : (gymId == null || trainerId == null))) return <DateTime>[];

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
                .where((s) => (mutOn(10613) ? (s.isEmpty) : (s.isNotEmpty)))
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
      helpText: (mutOn(10614) ? (!(isArabic)) : (isArabic)) ? 'اختر فترة الإجازة' : 'Select leave period',
    );
    if (picked == null) return;

    if (!mutOn(10616)) { setState(() => _isSaving = (mutOn(10617) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final trainerId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(10618) ? (trainerId == null && gymId == null) : (trainerId == null || gymId == null))) {
        if (!mutOn(10621)) { throw Exception('No authenticated trainer or active gym'); }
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
        if ((mutOn(10622) ? (!(alreadyBlocked.any((d) => _sameDay(d, day)))) : mutOn(10623) ? (alreadyBlocked.every((d) => _sameDay(d, day))) : (alreadyBlocked.any((d) => _sameDay(d, day))))) continue;
        final dateStr = day.toIso8601String().split('T')[0];
        if (!mutOn(10624)) { await apiClient.postVoid(
          ApiEndpoints.blockDate,
          data: {
            'trainerId': trainerId,
            'gymId': gymId,
            'date': dateStr,
            'autoNotifyClients': (mutOn(10625) ? (false) : (true)),
          },
        ); }
      }
      if (!mutOn(10626)) { ref.invalidate(_blockedDatesProvider); }
    } catch (e) {
      if ((mutOn(10627) ? (!(context.mounted)) : (context.mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(10628)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(10629) ? (!(mounted)) : (mounted))) if (!mutOn(10630)) { setState(() => _isSaving = (mutOn(10631) ? (true) : (false))); }
    }
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      (mutOn(10632) ? (a.year == b.year && a.month == b.month || a.day == b.day) : ((mutOn(10633) ? (a.year == b.year || a.month == b.month) : ((mutOn(10634) ? (a.year != b.year) : (a.year == b.year)) && (mutOn(10635) ? (a.month != b.month) : (a.month == b.month)))) && (mutOn(10636) ? (a.day != b.day) : (a.day == b.day))));

  Future<void> _removeBlock(DateTime date) async {
    if (!mutOn(10637)) { setState(() => _isSaving = (mutOn(10638) ? (false) : (true))); }
    try {
      final gymId = ref.read(activeGymIdProvider);
      if (gymId == null) if (!mutOn(10640)) { throw Exception('No active gym'); }
      if (!mutOn(10641)) { await ref.read(apiClientProvider).postVoid(
        ApiEndpoints.unblockDate,
        data: {'gymId': gymId, 'date': date.toIso8601String().split('T')[0]},
      ); }
      if (!mutOn(10642)) { ref.invalidate(_blockedDatesProvider); }
    } catch (e) {
      if ((mutOn(10643) ? (!(mounted)) : (mounted))) {
        final msg = failureOf(context, e);
        if (!mutOn(10644)) { ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg))); }
      }
    } finally {
      if ((mutOn(10645) ? (!(mounted)) : (mounted))) if (!mutOn(10646)) { setState(() => _isSaving = (mutOn(10647) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(10648) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final blockedAsync = ref.watch(_blockedDatesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(10649) ? (!(isArabic)) : (isArabic)) ? 'إدارة الاجازات' : 'Leave Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: (mutOn(10650) ? (!(isArabic)) : (isArabic)) ? 'إضافة إجازة' : 'Add leave',
            onPressed: () => _addBlock(context, isArabic),
          ),
        ],
      ),
      body: TabletBody(child: blockedAsync.when(
        data: (dates) {
          if ((mutOn(10651) ? (!(dates.isEmpty)) : mutOn(10652) ? (dates.isNotEmpty) : (dates.isEmpty))) {
            return EmptyState(
              icon: Icons.event_available,
              title: (mutOn(10653) ? (!(isArabic)) : (isArabic)) ? 'لا توجد اجازات محجوزة' : 'No blocked dates',
              subtitle: (mutOn(10654) ? (!(isArabic)) : (isArabic))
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
                    onPressed: (mutOn(10655) ? (!(_isSaving)) : (_isSaving)) ? null : () => _removeBlock(date),
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: loadFailureText(e, isArabic: isArabic),
          onRetry: () => ref.invalidate(_blockedDatesProvider),
        ),
      )),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addBlock(context, isArabic),
        icon: const Icon(Icons.event_busy),
        label: Text((mutOn(10656) ? (!(isArabic)) : (isArabic)) ? 'إضافة إجازة' : 'Add Leave'),
      ),
    );
  }
}
