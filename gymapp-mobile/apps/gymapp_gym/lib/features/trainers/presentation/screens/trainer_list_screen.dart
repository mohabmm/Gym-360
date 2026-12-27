import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/trainers_provider.dart';

class TrainerListScreen extends ConsumerWidget {
  const TrainerListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainers = ref.watch(trainersProvider);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    // Owner, manager and receptionist can all add a coach at the desk.
    final auth = ref.watch(authProvider).valueOrNull;
    final canAdd = auth?.hasPermission(StaffPermission.addTrainer) ?? false;
    // Sign-up requests are approved or rejected by the owner or a manager only.
    final canApprove = auth?.hasPermission(StaffPermission.approveTrainer) ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'المدربون' : 'Trainers'),
        actions: [
          if (canApprove)
            TextButton(
              onPressed: () => context.push(RoutePaths.pendingTrainers),
              child: Text(isArabic ? 'طلبات الانضمام' : 'Pending'),
            ),
        ],
      ),
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: () => context.push(RoutePaths.addTrainer),
              icon: const Icon(Icons.person_add_alt_1),
              label: Text(isArabic ? 'إضافة مدرب' : 'Add Trainer'),
            )
          : null,
      body: TabletBody(child: trainers.when(
        data: (items) {
          if (items.isEmpty) {
            return EmptyState(
              icon: Icons.fitness_center_outlined,
              title: isArabic ? 'لا يوجد مدربون' : 'No trainers',
              subtitle: isArabic ? 'لا يوجد مدربون مسجلون في صالتك' : 'No trainers registered at your gym',
              actionLabel: canAdd ? (isArabic ? 'إضافة مدرب' : 'Add Trainer') : null,
              onAction: canAdd ? () => context.push(RoutePaths.addTrainer) : null,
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
                            // The server lists who asked to join along with the gym's own coaches.
                            if (t.status?.toLowerCase() == 'pending') ...[
                              const SizedBox(height: 6),
                              DeskPill(isArabic ? 'لسه ما اتقبلش' : 'Not accepted yet', color: AppColors.warning),
                            ],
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
          message: isArabic ? 'خطأ في تحميل المدربين' : 'Error loading trainers',
          onRetry: () => ref.invalidate(trainersProvider),
        ),
      )),
    );
  }
}
