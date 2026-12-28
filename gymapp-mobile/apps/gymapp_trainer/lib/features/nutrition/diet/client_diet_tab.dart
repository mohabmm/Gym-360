import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/coach_lists.dart';
import '../../../core/stop_plan.dart';
import 'client_diet_strings.dart';
import 'diet_api.dart';
import 'diet_draft.dart';
import 'diet_flow.dart';
import 'diet_load_failed.dart';
import 'diet_plan_card.dart';
import 'diet_week.dart';
import 'diet_week_card.dart';

/// The client's diet on their page: how their last 7 days went and what to ask about at the next
/// session, then the plan they follow, to change or replace.
class ClientDietTab extends ConsumerWidget {
  final String clientId;
  final bool isArabic;

  const ClientDietTab({super.key, required this.clientId, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ClientDietStrings(isArabic);
    final diet = ref.watch(clientDietProvider(clientId));
    return RefreshIndicator(
      onRefresh: () => ref.refresh(clientDietProvider(clientId).future),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: diet.whenLastData(
          loading: () => const [Center(child: CircularProgressIndicator())],
          error: (_, __) => [
            DietLoadFailed(s: s, onRetry: () => ref.invalidate(clientDietProvider(clientId))),
          ],
          data: (d) => _content(context, ref, d, s),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, WidgetRef ref, ClientDietModel diet, ClientDietStrings s) {
    void give() => startDietForClient(context, clientId);
    final plan = diet.plan;
    if (plan == null) return [_NoDiet(s: s, onGive: give)];
    return [
      if (diet.lastWeek.isNotEmpty) ...[
        DietWeekCard(week: DietWeek(diet.lastWeek), s: s),
        const SizedBox(height: 12),
      ],
      DietPlanCard(
        plan: plan,
        s: s,
        onEdit: () => openDietEditor(context, clientId, DietDraft.fromPlan(plan)),
        onReplace: give,
        onKeepAsTemplate: () => openTemplateEditor(context, DietDraft.copyOf(plan)),
        onStop: () => askToStopPlan(
          context,
          StopPlanStrings.food(isArabic),
          () => ref.read(dietApiProvider).stop(clientId),
        ),
      ),
    ];
  }
}

class _NoDiet extends StatelessWidget {
  final ClientDietStrings s;
  final VoidCallback onGive;

  const _NoDiet({required this.s, required this.onGive});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const IconTile(Icons.restaurant_menu_rounded),
          const SizedBox(width: 12),
          Expanded(child: Text(s.noDiet, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 10),
        Text(s.noDietHint, style: text.bodyMedium),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: const Key('client-diet-give'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: onGive,
          icon: const Icon(Icons.restaurant_menu_rounded),
          label: Text(s.giveDiet),
        ),
      ]),
    );
  }
}
