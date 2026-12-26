import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'meal_plan_strings.dart';
import 'today_meal_tiles.dart';

/// Ticking a meal of today from the plan: its state now and what the taps do.
class PlanMealTick {
  final TodayMealModel meal;

  /// This meal's tick is on its way.
  final bool sending;

  /// Null while any tick is on its way.
  final void Function(MealTap tap)? onAte;
  final VoidCallback? onTakeBack;

  const PlanMealTick({required this.meal, required this.sending, required this.onAte, required this.onTakeBack});
}

/// A meal of the plan: every food with its amount, the coach's note, and the swap one tap away.
/// Only a meal of today has a circle to tick.
class PlanMealCard extends StatelessWidget {
  final DietMealModel meal;
  final DietMealModel? swap;
  final MealPlanStrings s;
  final PlanMealTick? tick;

  const PlanMealCard({super.key, required this.meal, required this.swap, required this.s, this.tick});

  @override
  Widget build(BuildContext context) {
    final note = meal.note?.trim() ?? '';
    final swap = this.swap;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.fromLTRB(16, 14, 16, swap == null ? 14 : 2),
      child: Material(
        type: MaterialType.transparency,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _heading(context),
          const SizedBox(height: 8),
          for (final food in meal.foods) _FoodLine(food: food, s: s),
          if (note.isNotEmpty) CoachMealNote(s.coachNote(meal)),
          if (swap != null) _Swap(swap: swap, s: s, tick: tick),
        ]),
      ),
    );
  }

  Widget _heading(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tick = this.tick;
    return Row(children: [
      IconTile(mealIcon(meal.mealType), tone: IconTileTone.gold),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(meal.plateName(s.isArabic), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text([s.slot(meal), if (meal.calories > 0) s.kcal(meal.calories)].join(' · '), style: text.bodySmall),
        ]),
      ),
      if (tick != null) _Tick(tick: tick, s: s),
    ]);
  }
}

/// The circle: a tap logs the meal, another takes it back.
class _Tick extends StatelessWidget {
  final PlanMealTick tick;
  final MealPlanStrings s;

  const _Tick({required this.tick, required this.s});

  @override
  Widget build(BuildContext context) {
    final meal = tick.meal;
    final onAte = tick.onAte;
    if (tick.sending) {
      return const SizedBox.square(
        dimension: 48,
        child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    return IconButton(
      key: Key('plan-meal-${meal.done ? 'undo' : 'ate'}-${meal.index}'),
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      tooltip: s.tickHint(meal),
      icon: MealMark(done: meal.done),
      onPressed: meal.done ? tick.onTakeBack : (onAte == null ? null : () => onAte(MealTap(meal.index))),
    );
  }
}

class _FoodLine extends StatelessWidget {
  final DietFoodModel food;
  final MealPlanStrings s;

  const _FoodLine({required this.food, required this.s});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(food.displayName(s.isArabic), style: text.bodyMedium)),
        const SizedBox(width: 12),
        Text(s.amount(food), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// «البديل: كفتة ورز ⌄»: opens the swap's foods. Today it can be logged from here too.
class _Swap extends StatelessWidget {
  final DietMealModel swap;
  final MealPlanStrings s;
  final PlanMealTick? tick;

  const _Swap({required this.swap, required this.s, required this.tick});

  bool get _wasEaten => tick != null && tick!.meal.done && tick!.meal.ateAlternative;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tick = this.tick;
    final onAte = tick?.onAte;
    return ExpansionTile(
      initiallyExpanded: _wasEaten,
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 10),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      shape: const Border(),
      collapsedShape: const Border(),
      textColor: Theme.of(context).colorScheme.onSurface,
      iconColor: context.mutedText,
      collapsedIconColor: context.mutedText,
      title: Text(s.swapTitle(swap), style: text.titleSmall),
      subtitle: swap.calories > 0 ? Text(s.kcal(swap.calories), style: text.bodySmall) : null,
      children: [
        for (final food in swap.foods) _FoodLine(food: food, s: s),
        if (tick != null && !tick.meal.done)
          TextButton.icon(
            key: Key('plan-meal-swap-${tick.meal.index}'),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44), foregroundColor: context.linkText),
            onPressed: onAte == null ? null : () => onAte(MealTap(tick.meal.index, alternative: true)),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(s.ateTheSwap),
          ),
      ],
    );
  }
}
