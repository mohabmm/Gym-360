import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/router.dart';
import '../../../core/widgets/forward_chevron.dart';
import '../data/coach_overview.dart';
import 'client_plans_strings.dart';

/// Home: "2 clients without a plan" when the coach has clients (usually new ones) with no plan
/// yet; nothing otherwise. A plan stays optional: the card only points to where to write one.
class NoPlanClientsCard extends ConsumerWidget {
  const NoPlanClientsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ClientPlansStrings((mutOn(10068) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    final overview = ref.watch(coachPlanOverviewProvider).valueOrNull;
    if (overview == null || (mutOn(10071) ? (overview.withoutPlan.isNotEmpty) : (overview.withoutPlan.isEmpty))) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: AppCard(
        key: const ValueKey('no-plan-clients-card'),
        onTap: () => context.push(AppRoutes.clientPlans),
        child: Row(children: [
          Icon(Icons.assignment_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.noPlanCount(overview), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(s.noPlanCardSubtitle, style: theme.textTheme.bodySmall),
            ]),
          ),
          const ForwardChevron(),
        ]),
      ),
    );
  }
}
