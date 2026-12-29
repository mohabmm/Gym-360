import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/permissions.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../providers/trainers_provider.dart';
import 'coach_leaves_screen.dart';

class TrainerListScreen extends ConsumerWidget {
  const TrainerListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainers = ref.watch(trainersProvider);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    String t(String arabic, String english) => isArabic ? arabic : english;
    // Owner, manager and receptionist can all add a coach at the desk.
    final auth = ref.watch(authProvider).valueOrNull;
    final canAdd = auth?.hasPermission(StaffPermission.addTrainer) ?? false;
    // Sign-up requests are approved or rejected by the owner or a manager only.
    final canApprove = auth?.hasPermission(StaffPermission.approveTrainer) ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(t('المدربون', 'Trainers')),
        actions: [
          if (canApprove)
            TextButton(
              onPressed: () => context.push(RoutePaths.pendingTrainers),
              child: Text(t('مدرب سجّل بنفسه', 'Signed up')),
            ),
        ],
      ),
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: () => context.push(RoutePaths.addTrainer),
              icon: const Icon(Icons.person_add_alt_1),
              label: Text(t('إضافة مدرب', 'Add Trainer')),
            )
          : null,
      body: TabletBody(child: trainers.when(
        data: (items) {
          final nobodyLeft = !canApprove || (ref.watch(coachesWhoLeftProvider).valueOrNull ?? const []).isEmpty;
          if (items.isEmpty && nobodyLeft) {
            return EmptyState(
              icon: Icons.fitness_center_outlined,
              title: t('لا يوجد مدربون', 'No trainers'),
              subtitle: t('لا يوجد مدربون مسجلون في الجيم', 'No trainers registered at your gym'),
              actionLabel: canAdd ? t('إضافة مدرب', 'Add Trainer') : null,
              onAction: canAdd ? () => context.push(RoutePaths.addTrainer) : null,
            );
          }
          final left = canApprove ? ref.watch(coachesWhoLeftProvider).valueOrNull ?? const <UserModel>[] : const <UserModel>[];
          return RefreshIndicator(
            onRefresh: () => ref.refresh(trainersProvider.future),
            child: ListView(
              // Room under the last coach so the add button never covers it.
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                for (final coach in left) _ClientsWaiting(coach: coach, isArabic: isArabic),
                for (final coach in items) _CoachRow(coach: coach, isArabic: isArabic),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorWidget(
          message: t('خطأ في تحميل المدربين', 'Error loading trainers'),
          onRetry: () => ref.invalidate(trainersProvider),
        ),
      )),
    );
  }
}

/// Clients of a coach who left, with nobody to go on with yet.
class _ClientsWaiting extends StatelessWidget {
  final UserModel coach;
  final bool isArabic;

  const _ClientsWaiting({required this.coach, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final name = coachTitle('${coach.firstName} ${coach.lastName}', isArabic: isArabic);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => CoachLeavesScreen(coach: coach, hasLeft: true))),
      child: Row(children: [
        const DeskIconTile(Icons.group_outlined, color: AppColors.warning),
        const SizedBox(width: 12),
        Expanded(
          child: Text(isArabic
              ? '$name ساب الجيم ولسه له عملاء بحصص باقية. اختار مين يكمل معاهم.'
              : '$name left and still has clients with sessions. Pick who goes on with them.'),
        ),
        const Icon(Icons.chevron_right, color: AppColors.grey400),
      ]),
    );
  }
}

class _CoachRow extends StatelessWidget {
  final UserModel coach;
  final bool isArabic;

  const _CoachRow({required this.coach, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final name = '${coach.firstName} ${coach.lastName}';
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () => context.push('/trainers/${coach.id}'),
      child: Row(children: [
        AvatarWidget(imageUrl: coach.photoUrl, name: name, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            if (coach.phone != null) PhoneText(coach.phone!, style: text.bodySmall?.copyWith(color: context.mutedText)),
            // The server lists who asked to join along with the gym's own coaches.
            if (coach.status?.toLowerCase() == 'pending') ...[
              const SizedBox(height: 6),
              DeskPill(isArabic ? 'لسه ما اتقبلش' : 'Not accepted yet', color: AppColors.warning),
            ],
          ]),
        ),
        const Icon(Icons.chevron_right, color: AppColors.grey400),
      ]),
    );
  }
}
