import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../communication/presentation/providers/communication_providers.dart';
import '../providers/home_providers.dart';
import '../../../../core/last_data.dart';

class NextSessionCard extends ConsumerWidget {
  const NextSessionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionsAsync = ref.watch(upcomingSessionsProvider);
    final theme = Theme.of(context);
    final isArabic = (mutOn(5079) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return sessionsAsync.when(
      skipError: ref.watch(keepLastDataProvider),
      // This list follows the Schedule tab's, so its reload counts as a new load: keep the card.
      skipLoadingOnReload: ref.watch(keepLastDataProvider),
      data: (sessions) {
        if ((mutOn(5080) ? (!(sessions.isEmpty)) : mutOn(5081) ? (sessions.isNotEmpty) : (sessions.isEmpty))) return const SizedBox.shrink();

        final next = (mutOn(5082) ? (sessions.last) : (sessions.first));
        final isToday = DateUtils.isSameDay(next.scheduledAt, DateTime.now());
        final memberships =
            ref.watch(authProvider).valueOrNull?.user?.gymMemberships ??
                const [];
        final trainerMatch = (mutOn(5083) ? (memberships.lastWhere(
          (m) => m.assignedTrainerId == next.trainerId,
          orElse: () => const GymMembershipModel(gymId: ''),
        )) : (memberships.firstWhere(
          (m) => (mutOn(5084) ? (m.assignedTrainerId != next.trainerId) : (m.assignedTrainerId == next.trainerId)),
          orElse: () => const GymMembershipModel(gymId: ''),
        )));
        final trainerName = trainerMatch.assignedTrainerName?.trim();
        final withTrainerLabel = (trainerName == null || (mutOn(5087) ? (trainerName.isNotEmpty) : (trainerName.isEmpty)))
            ? ((mutOn(5088) ? (!(isArabic)) : (isArabic)) ? 'مع المدرب' : 'with Trainer')
            : ((mutOn(5089) ? (!(isArabic)) : (isArabic)) ? 'مع $trainerName' : 'with $trainerName');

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
                      color: (mutOn(5090) ? (!(isToday)) : (isToday))
                          ? theme.colorScheme.primary.withOpacity(0.1)
                          : theme.colorScheme.secondary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.calendar_today,
                      color: (mutOn(5091) ? (!(isToday)) : (isToday))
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
                  IconButton(
                    icon: const Icon(Icons.chat_bubble_outline),
                    tooltip: (mutOn(5092) ? (!(isArabic)) : (isArabic)) ? 'محادثة' : 'Chat',
                    color: theme.colorScheme.primary,
                    onPressed: () =>
                        _startChat(context, ref, next.trainerId),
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

  Future<void> _startChat(
      BuildContext context, WidgetRef ref, String trainerId) async {
    final isArabic = (mutOn(5093) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final auth = ref.read(authProvider).valueOrNull;
    final gymId = auth?.currentGymId;
    if (gymId == null) {
      if ((mutOn(5095) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(5096)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(5097) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد جيم نشط' : 'No active gym'),
      )); }
      return;
    }
    try {
      final apiClient = ref.read(apiClientProvider);
      final conversationId = await apiClient.post<String>(
        ApiEndpoints.conversations,
        data: {'gymId': gymId, 'participant2': trainerId},
        parser: (data) => data.toString(),
      );
      if (!mutOn(5098)) { ref.read(activeConversationIdProvider.notifier).state =
          conversationId; }
      if (!mutOn(5099)) { ref.invalidate(conversationsProvider); }
      if ((mutOn(5100) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(5101)) { context.go(AppRoutes.chat); }
    } catch (_) {
      if ((mutOn(5102) ? (context.mounted) : (!context.mounted))) return;
      if (!mutOn(5103)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text((mutOn(5104) ? (!(isArabic)) : (isArabic))
            ? 'تعذر بدء المحادثة. حاول مرة أخرى.'
            : 'Could not start chat. Try again.'),
      )); }
    }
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
    final largeText = (mutOn(5105) ? (MediaQuery.textScalerOf(context).scale(1) >= 1) : mutOn(5106) ? (MediaQuery.textScalerOf(context).scale(1) <= 1) : (MediaQuery.textScalerOf(context).scale(1) > 1));
    if ((mutOn(5107) ? (!(largeText)) : (largeText))) {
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
          (mutOn(5108) ? (!(isArabic)) : (isArabic)) ? 'الجلسة القادمة' : 'Next Session',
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
    final locale = (mutOn(5109) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en';
    final isToday = DateUtils.isSameDay(at, DateTime.now());
    return Column(
      crossAxisAlignment: side,
      children: [
        Text(
          (mutOn(5110) ? (!(isToday)) : (isToday)) ? ((mutOn(5111) ? (!(isArabic)) : (isArabic)) ? 'اليوم' : 'Today') : DateFormatter.formatLong(at, locale: locale),
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: (mutOn(5112) ? (!(isToday)) : (isToday)) ? theme.colorScheme.primary : null,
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
