import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../communication/presentation/open_conversation.dart';
import '../providers/home_providers.dart';
import '../../../../core/last_data.dart';

class NextSessionCard extends ConsumerWidget {
  const NextSessionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionsAsync = ref.watch(upcomingSessionsProvider);
    final theme = Theme.of(context);
    final isArabic = (mutOn(4868) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return sessionsAsync.when(
      skipError: ref.watch(keepLastDataProvider),
      // This list follows the Schedule tab's, so its reload counts as a new load: keep the card.
      skipLoadingOnReload: ref.watch(keepLastDataProvider),
      data: (sessions) {
        if ((mutOn(4869) ? (!(sessions.isEmpty)) : mutOn(4870) ? (sessions.isNotEmpty) : (sessions.isEmpty))) return const SizedBox.shrink();

        final next = (mutOn(4871) ? (sessions.last) : (sessions.first));
        final isToday = DateUtils.isSameDay(next.scheduledAt, DateTime.now());
        final memberships =
            ref.watch(authProvider).valueOrNull?.user?.gymMemberships ??
                const [];
        final trainerMatch = (mutOn(4872) ? (memberships.lastWhere(
          (m) => m.assignedTrainerId == next.trainerId,
          orElse: () => const GymMembershipModel(gymId: ''),
        )) : (memberships.firstWhere(
          (m) => (mutOn(4873) ? (m.assignedTrainerId != next.trainerId) : (m.assignedTrainerId == next.trainerId)),
          orElse: () => const GymMembershipModel(gymId: ''),
        )));
        final trainerName = trainerMatch.assignedTrainerName?.trim();
        final withTrainerLabel = (trainerName == null || (mutOn(4876) ? (trainerName.isNotEmpty) : (trainerName.isEmpty)))
            ? ((mutOn(4877) ? (!(isArabic)) : (isArabic)) ? 'مع المدرب' : 'with Trainer')
            : ((mutOn(4878) ? (!(isArabic)) : (isArabic)) ? 'مع $trainerName' : 'with $trainerName');

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: InkWell(
            onTap: () => context.go(AppRoutes.schedule),
            borderRadius: BorderRadius.circular(AppConstants.borderRadius),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius:
                    BorderRadius.circular(AppConstants.borderRadius),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: (mutOn(4879) ? (!(isToday)) : (isToday))
                          ? theme.colorScheme.primary.withOpacity(0.1)
                          : theme.colorScheme.secondary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.calendar_today,
                      color: (mutOn(4880) ? (!(isToday)) : (isToday))
                          ? theme.colorScheme.primary
                          : theme.colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _WithWhomAndWhen(
                      at: next.scheduledAt,
                      withTrainer: withTrainerLabel,
                      isArabic: isArabic,
                    ),
                  ),
                  const SizedBox(width: 4),
                  FeatureFlagGate(
                    flag: FeatureFlagKeys.communicationChat,
                    child: IconButton(
                      icon: const Icon(Icons.chat_bubble_outline),
                      tooltip: (mutOn(4881) ? (!(isArabic)) : (isArabic)) ? 'محادثة' : 'Chat',
                      color: theme.colorScheme.primary,
                      onPressed: () => openChatWith(context, ref, next.trainerId),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.onSurface.withOpacity(0.3),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: ShimmerCard(height: 80),
      ),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}

/// Who the session is with, and its date and time beside that. With large text there is no
/// room for both on a phone: the date and time go underneath.
class _WithWhomAndWhen extends StatelessWidget {
  final DateTime at;
  final String withTrainer;
  final bool isArabic;

  const _WithWhomAndWhen({required this.at, required this.withTrainer, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final largeText = (mutOn(4882) ? (MediaQuery.textScalerOf(context).scale(1) >= 1) : mutOn(4883) ? (MediaQuery.textScalerOf(context).scale(1) <= 1) : (MediaQuery.textScalerOf(context).scale(1) > 1));
    if ((mutOn(4884) ? (!(largeText)) : (largeText))) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_withWhom(context, maxLines: 2), const SizedBox(height: 4), _when(context, CrossAxisAlignment.start)],
      );
    }
    return Row(children: [
      Expanded(child: _withWhom(context, maxLines: 1)),
      _when(context, CrossAxisAlignment.end),
    ]);
  }

  Widget _withWhom(BuildContext context, {required int maxLines}) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          (mutOn(4885) ? (!(isArabic)) : (isArabic)) ? 'الجلسة القادمة' : 'Next Session',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
        ),
        const SizedBox(height: 2),
        Text(
          withTrainer,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _when(BuildContext context, CrossAxisAlignment side) {
    final theme = Theme.of(context);
    final locale = (mutOn(4886) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en';
    final isToday = DateUtils.isSameDay(at, DateTime.now());
    return Column(
      crossAxisAlignment: side,
      children: [
        Text(
          (mutOn(4887) ? (!(isToday)) : (isToday)) ? ((mutOn(4888) ? (!(isArabic)) : (isArabic)) ? 'اليوم' : 'Today') : DateFormatter.formatLong(at, locale: locale),
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: (mutOn(4889) ? (!(isToday)) : (isToday)) ? theme.colorScheme.primary : null,
          ),
        ),
        Text(
          DateFormatter.formatTime(at, locale: locale),
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
