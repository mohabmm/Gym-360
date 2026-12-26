import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/trainers_provider.dart';

class TrainerListScreen extends ConsumerWidget {
  const TrainerListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainers = ref.watch(trainersProvider);
    final isArabic = (mutOn(17138) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    // Owner, manager and receptionist can all add a coach at the desk.
    final auth = ref.watch(authProvider).valueOrNull;
    final canAdd = auth?.hasPermission(StaffPermission.addTrainer) ?? (mutOn(17139) ? (true) : (false));
    // Sign-up requests are approved or rejected by the owner or a manager only.
    final canApprove = auth?.hasPermission(StaffPermission.approveTrainer) ?? (mutOn(17140) ? (true) : (false));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(17141) ? (!(isArabic)) : (isArabic)) ? 'المدربون' : 'Trainers'),
        actions: [
          if ((mutOn(17142) ? (!(canApprove)) : (canApprove)))
            TextButton(
              onPressed: () => context.push(RoutePaths.pendingTrainers),
              child: Text((mutOn(17143) ? (!(isArabic)) : (isArabic)) ? 'طلبات الانضمام' : 'Pending'),
            ),
        ],
      ),
      floatingActionButton: (mutOn(17144) ? (!(canAdd)) : (canAdd))
          ? FloatingActionButton.extended(
              onPressed: () => context.push(RoutePaths.addTrainer),
              icon: const Icon(Icons.person_add_alt_1),
              label: Text((mutOn(17145) ? (!(isArabic)) : (isArabic)) ? 'إضافة مدرب' : 'Add Trainer'),
            )
          : null,
      body: TabletBody(child: trainers.when(
        data: (items) {
          if ((mutOn(17146) ? (!(items.isEmpty)) : mutOn(17147) ? (items.isNotEmpty) : (items.isEmpty))) {
            return EmptyState(
              icon: Icons.fitness_center_outlined,
              title: (mutOn(17148) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد مدربون' : 'No trainers',
              subtitle: (mutOn(17149) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد مدربون مسجلون في صالتك' : 'No trainers registered at your gym',
              actionLabel: (mutOn(17150) ? (!(canAdd)) : (canAdd)) ? ((mutOn(17151) ? (!(isArabic)) : (isArabic)) ? 'إضافة مدرب' : 'Add Trainer') : null,
              onAction: (mutOn(17152) ? (!(canAdd)) : (canAdd)) ? () => context.push(RoutePaths.addTrainer) : null,
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(trainersProvider.future),
            child: ListView.builder(
              // Room under the last coach so the add button never covers it.
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final t = items[index];
                return AppCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  onTap: () => context.push('/trainers/${t.id}'),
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
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            if (t.phone != null)
                              PhoneText(t.phone!,
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.grey500)),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.grey400),
                    ],
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: (mutOn(17154) ? (!(isArabic)) : (isArabic)) ? 'خطأ في تحميل المدربين' : 'Error loading trainers',
          onRetry: () => ref.invalidate(trainersProvider),
        ),
      )),
    );
  }
}
