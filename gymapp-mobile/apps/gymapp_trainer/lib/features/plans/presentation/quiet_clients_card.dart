import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/router.dart';
import '../../../core/widgets/forward_chevron.dart';
import '../data/coach_overview.dart';
import 'client_plans_strings.dart';

/// Home: "3 clients need a nudge" when clients with a plan went quiet; nothing otherwise.
class QuietClientsCard extends ConsumerWidget {
  const QuietClientsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ClientPlansStrings((mutOn(10048) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    final overview = ref.watch(coachPlanOverviewProvider).valueOrNull;
    if (overview == null || (mutOn(10051) ? (overview.quiet.isNotEmpty) : (overview.quiet.isEmpty))) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: AppCard(
        key: const ValueKey('quiet-clients-card'),
        onTap: () => context.push(AppRoutes.clientPlans),
        child: Row(children: [
          const Icon(Icons.notifications_active_outlined, color: AppColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.needsNudgeCount(overview), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(s.clientPlansSubtitle, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
          const ForwardChevron(),
        ]),
      ),
    );
  }
}
