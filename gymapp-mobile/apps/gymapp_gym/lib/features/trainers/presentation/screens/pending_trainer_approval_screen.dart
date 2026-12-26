import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../providers/trainers_provider.dart';
import '../../../../core/error_text.dart';

class PendingTrainerApprovalScreen extends ConsumerWidget {
  const PendingTrainerApprovalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingTrainersProvider);
    final isArabic = (mutOn(17102) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final canApprove =
        ref.watch(authProvider).valueOrNull?.hasPermission(StaffPermission.approveTrainer) ?? (mutOn(17103) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(17104) ? (!(isArabic)) : (isArabic)) ? 'طلبات انضمام المدربين' : 'Pending Trainer Requests'),
      ),
      body: TabletBody(child: pending.when(
        data: (items) {
          if ((mutOn(17105) ? (!(items.isEmpty)) : mutOn(17106) ? (items.isNotEmpty) : (items.isEmpty))) {
            return EmptyState(
              icon: Icons.check_circle_outline,
              title: (mutOn(17107) ? (!(isArabic)) : (isArabic)) ? 'لا توجد طلبات' : 'No pending requests',
              subtitle: (mutOn(17108) ? (!(isArabic)) : (isArabic)) ? 'جميع الطلبات تمت معالجتها' : 'All requests have been processed',
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(pendingTrainersProvider.future),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final t = items[index];
                return AppCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      AvatarWidget(
                        imageUrl: t.photoUrl,
                        name: '${t.firstName} ${t.lastName}',
                        size: 48,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${t.firstName} ${t.lastName}',
                              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            if (t.phone != null) PhoneText(t.phone!),
                          ],
                        ),
                      ),
                      if ((mutOn(17110) ? (!(canApprove)) : (canApprove)))
                        Row(
                          mainAxisSize: (mutOn(17111) ? (MainAxisSize.max) : (MainAxisSize.min)),
                          children: [
                            IconButton(
                              icon: const Icon(Icons.check_circle, color: AppColors.success),
                              tooltip: (mutOn(17112) ? (!(isArabic)) : (isArabic)) ? 'قبول' : 'Approve',
                              onPressed: () => _approve(context, ref, t.id, isArabic),
                            ),
                            IconButton(
                              icon: const Icon(Icons.cancel, color: AppColors.error),
                              tooltip: (mutOn(17113) ? (!(isArabic)) : (isArabic)) ? 'رفض' : 'Reject',
                              onPressed: () => _reject(context, ref, t.id, isArabic),
                            ),
                          ],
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
          message: (mutOn(17114) ? (!(isArabic)) : (isArabic)) ? 'خطأ في التحميل' : 'Error loading requests',
          onRetry: () => ref.invalidate(pendingTrainersProvider),
        ),
      )),
    );
  }

  Future<void> _approve(
      BuildContext context, WidgetRef ref, String trainerId, bool isArabic) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      // migrated to currentGymIdProvider
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(17115)) { await apiClient.post<void>(
        '${ApiEndpoints.gymTrainers(GymId(gymId))}/$trainerId/approve',
        parser: (_) {},
      ); }
      if (!mutOn(17116)) { ref.invalidate(pendingTrainersProvider); }
      if (!mutOn(17117)) { ref.invalidate(trainersProvider); }
    } catch (e) {
      if ((mutOn(17118) ? (!(context.mounted)) : (context.mounted))) {
        if (!mutOn(17119)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    }
  }

  Future<void> _reject(
      BuildContext context, WidgetRef ref, String trainerId, bool isArabic) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      // migrated to currentGymIdProvider
      final gymId = ref.read(currentGymIdProvider);
      if (!mutOn(17120)) { await apiClient.post<void>(
        '${ApiEndpoints.gymTrainers(GymId(gymId))}/$trainerId/reject',
        parser: (_) {},
      ); }
      if (!mutOn(17121)) { ref.invalidate(pendingTrainersProvider); }
    } catch (e) {
      if ((mutOn(17122) ? (!(context.mounted)) : (context.mounted))) {
        if (!mutOn(17123)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(staffErrorText(e)))); }
      }
    }
  }
}
