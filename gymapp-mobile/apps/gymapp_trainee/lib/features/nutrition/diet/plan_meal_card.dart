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

  bool get _ateSwap => swap != null && (tick?.meal.done ?? false) && tick!.meal.ateAlternative;

  /// What was eaten comes first, as on the home card; the other one waits under the arrow.
  DietMealModel get _plate => _ateSwap ? swap! : meal;

  @override
  Widget build(BuildContext context) {
    final note = meal.note?.trim() ?? '';
    final other = _ateSwap ? meal : swap;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.fromLTRB(16, 14, 16, other == null ? 14 : 2),
      child: Material(
        type: MaterialType.transparency,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _heading(context),
          const SizedBox(height: 8),
          for (final food in _plate.foods) _FoodLine(food: food, s: s),
          if (note.isNotEmpty) CoachMealNote(s.coachNote(meal)),
          if (other != null) _Other(plate: other, title: _ateSwap ? s.mealTitle(other) : s.swapTitle(other), s: s, tick: tick),
        ]),
      ),
    );
  }

  String get _under => [s.slot(meal), if (meal.calories > 0) s.kcal(meal.calories)].join(' · ');

  Widget _heading(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tick = this.tick;
    return Row(children: [
      IconTile(mealIcon(meal.mealType), tone: IconTileTone.gold),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_plate.plateName(s.isArabic), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text(tick == null ? _under : s.under(tick.meal), style: text.bodySmall),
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

/// «البديل: كفتة ورز ⌄»: opens the swap's foods, to log it from here today. After the swap was eaten,
/// the meal it took the place of.
class _Other extends StatelessWidget {
  final DietMealModel plate;
  final String title;
  final MealPlanStrings s;
  final PlanMealTick? tick;

  const _Other({required this.plate, required this.title, required this.s, required this.tick});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tick = this.tick;
    final onAte = tick?.onAte;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 10),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      shape: const Border(),
      collapsedShape: const Border(),
      textColor: Theme.of(context).colorScheme.onSurface,
      iconColor: context.mutedText,
      collapsedIconColor: context.mutedText,
      title: Text(title, style: text.titleSmall),
      subtitle: plate.calories > 0 ? Text(s.kcal(plate.calories), style: text.bodySmall) : null,
      children: [
        for (final food in plate.foods) _FoodLine(food: food, s: s),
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
