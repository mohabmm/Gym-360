import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'diet_api.dart';
import 'diet_draft.dart';
import 'diet_flow.dart';
import 'trainer_diet_strings.dart';

/// The client's diet on their page: their target, how many meals they ticked each of the
/// last 7 days (to talk about at the next session), and giving or replacing the diet.
class ClientDietTab extends ConsumerWidget {
  final String clientId;
  final bool isArabic;

  const ClientDietTab({super.key, required this.clientId, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = TrainerDietStrings(isArabic);
    final diet = ref.watch(clientDietProvider(clientId));
    return RefreshIndicator(
      onRefresh: () => ref.refresh(clientDietProvider(clientId).future),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: diet.when(
          loading: () => const [Center(child: CircularProgressIndicator())],
          error: (_, __) => [
            Text(s.loadFailed, textAlign: TextAlign.center),
            TextButton(onPressed: () => ref.invalidate(clientDietProvider(clientId)), child: Text(s.retry)),
          ],
          data: (d) => [
            if (d.plan == null) _Empty(s: s) else _Current(diet: d, s: s),
            const SizedBox(height: 12),
            ..._actions(context, ref, s, d.plan),
          ],
        ),
      ),
    );
  }

  /// No plan: give one. With a plan: change it first, a new one in its place second.
  List<Widget> _actions(BuildContext context, WidgetRef ref, TrainerDietStrings s, DietPlanModel? plan) {
    void start() => startDietForClient(context, ref, clientId);
    if (plan == null) {
      return [
        FilledButton.icon(
          key: const Key('client-diet-give'),
          onPressed: start,
          icon: const Icon(Icons.restaurant_menu),
          label: Text(s.giveDiet),
        ),
      ];
    }
    return [
      FilledButton.icon(
        key: const Key('client-diet-edit'),
        onPressed: () => openDietEditor(context, clientId, DietDraft.fromPlan(plan)),
        icon: const Icon(Icons.edit_outlined),
        label: Text(s.editDiet),
      ),
      const SizedBox(height: 4),
      TextButton.icon(
        key: const Key('client-diet-give'),
        onPressed: start,
        icon: const Icon(Icons.restaurant_menu),
        label: Text(s.newDiet),
      ),
    ];
  }
}

/// The meals the client has, closed until the coach asks for them.
class _PlanMeals extends StatelessWidget {
  final DietPlanModel plan;
  final TrainerDietStrings s;

  const _PlanMeals({required this.plan, required this.s});

  @override
  Widget build(BuildContext context) {
    final draft = DietDraft.fromPlan(plan);
    if (draft.meals.isEmpty) return const SizedBox.shrink();
    return ExpansionTile(
      key: const Key('client-diet-meals'),
      tilePadding: EdgeInsets.zero,
      shape: const Border(),
      title: Text(s.planMeals),
      children: [
        for (final meal in draft.meals)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text([
              s.mealType(meal.type),
              if (meal.plate.calories > 0) s.kcal(meal.plate.calories),
              if (!draft.isEveryDay) s.days(meal.days),
            ].join(' · ')),
            subtitle: Text([for (final f in meal.plate.foods) s.food(f)].join(' · ')),
          ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  final TrainerDietStrings s;

  const _Empty({required this.s});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.noDiet, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(s.noDietHint),
          ]),
        ),
      );
}

class _Current extends StatelessWidget {
  final ClientDietModel diet;
  final TrainerDietStrings s;

  const _Current({required this.diet, required this.s});

  @override
  Widget build(BuildContext context) {
    final plan = diet.plan!;
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(plan.displayName(s.isArabic), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          if (plan.dailyCalories > 0) Text('${s.dailyTarget}: ${s.kcal(plan.dailyCalories)}'),
          _Macros(plan: plan, s: s),
          _PlanMeals(plan: plan, s: s),
          const Divider(height: 20),
          Text(s.lastWeek(diet), key: const Key('client-diet-week')),
          const SizedBox(height: 8),
          _WeekBars(days: diet.lastWeek, s: s),
          const SizedBox(height: 6),
          Text(s.talkAtSession, style: theme.textTheme.bodySmall),
        ]),
      ),
    );
  }
}

/// Protein, carbs and fat; nothing when the plan has none.
class _Macros extends StatelessWidget {
  final DietPlanModel plan;
  final TrainerDietStrings s;

  const _Macros({required this.plan, required this.s});

  @override
  Widget build(BuildContext context) {
    if (!plan.hasMacros) return const SizedBox.shrink();
    return Text(
      '${s.protein} ${s.grams(plan.proteinGrams)} · ${s.carbs} ${s.grams(plan.carbsGrams)} · ${s.fat} ${s.grams(plan.fatGrams)}',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}

class _WeekBars extends StatelessWidget {
  final List<DietDayAdherenceModel> days;
  final TrainerDietStrings s;

  const _WeekBars({required this.days, required this.s});

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final d in days)
          Expanded(
            child: Column(children: [
              SizedBox(
                height: 48,
                width: 14,
                // Left to right before the turn, so the bar grows from the bottom in Arabic too.
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: LinearProgressIndicator(
                      value: d.mealsPlanned == 0 ? 0 : d.mealsDone / d.mealsPlanned,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(s.weekdayShort(d.date.weekday % 7), style: Theme.of(context).textTheme.labelSmall),
            ]),
          ),
      ]);
}
