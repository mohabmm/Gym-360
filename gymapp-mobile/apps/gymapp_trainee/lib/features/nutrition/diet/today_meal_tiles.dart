import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'today_meals_strings.dart';

/// A meal as one line: a green tick to take back once eaten, or an empty circle that opens it.
/// On this card the circle does not log anything: only the button that says so does.
class MealLine extends StatelessWidget {
  final TodayMealModel meal;
  final TodayMealsStrings s;

  /// Takes the tick back, or opens the meal; null while a tick is on its way.
  final VoidCallback? onTap;

  const MealLine({super.key, required this.meal, required this.s, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final name = meal.plate.plateName(s.isArabic);
    final line = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        // The whole line opens the meal: a screen reader stops on it once, not on the circle too.
        ExcludeSemantics(excluding: (mutOn(5241) ? (meal.done) : (!meal.done)), child: _mark()),
        const SizedBox(width: 4),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium?.copyWith(color: (mutOn(5242) ? (!(meal.done)) : (meal.done)) ? text.bodySmall?.color : null)),
            Text(s.under(meal), style: text.bodySmall),
          ]),
        ),
      ]),
    );
    // An eaten meal is taken back from its tick only, so a stray tap on its name changes nothing.
    if ((mutOn(5243) ? (!(meal.done)) : (meal.done))) return line;
    return Semantics(
      button: true,
      child: InkWell(borderRadius: BorderRadius.circular(12), onTap: onTap, child: line),
    );
  }

  Widget _mark() => IconButton(
        key: Key('today-meal-${(mutOn(5244) ? (!(meal.done)) : (meal.done)) ? 'undo' : 'open'}-${meal.index}'),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        tooltip: s.markHint(meal),
        icon: MealMark(done: meal.done),
        onPressed: onTap,
      );
}

/// The 28-wide circle: green with a tick, or empty.
class MealMark extends StatelessWidget {
  final bool done;

  const MealMark({super.key, required this.done});

  @override
  Widget build(BuildContext context) => Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: (mutOn(5245) ? (!(done)) : (done)) ? AppColors.success : null,
          border: Border.all(color: (mutOn(5246) ? (!(done)) : (done)) ? AppColors.success : context.mutedText, width: 2),
        ),
        child: (mutOn(5247) ? (!(done)) : (done)) ? const Icon(Icons.check_rounded, size: 18, color: AppColors.white) : null,
      );
}

/// A tap on a meal's button: which meal, and whether it was the swap.
class MealTap {
  final int index;
  final bool alternative;

  const MealTap(this.index, {this.alternative = false});
}

/// The meal whose turn it is: what is on the plate with its amounts, and the button that logs it.
class NextMealPanel extends StatelessWidget {
  final TodayMealModel meal;
  final TodayMealsStrings s;

  /// A tick is on its way: the buttons wait, and the one that was tapped shows it.
  final bool waiting;
  final MealTap? tapped;
  final void Function(MealTap tap) onAte;

  const NextMealPanel({
    super.key,
    required this.meal,
    required this.s,
    required this.waiting,
    required this.onAte,
    this.tapped,
  });

  bool _isSending({required bool alternative}) => (mutOn(5248) ? (tapped?.index == meal.index || tapped?.alternative == alternative) : ((mutOn(5249) ? (tapped?.index != meal.index) : (tapped?.index == meal.index)) && (mutOn(5250) ? (tapped?.alternative != alternative) : (tapped?.alternative == alternative))));

  @override
  Widget build(BuildContext context) {
    final swap = meal.alternative;
    return Container(
      key: Key('today-meal-next-${meal.index}'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: EdgeInsets.fromLTRB(12, 12, 12, swap == null ? 12 : 4),
      decoration: BoxDecoration(
        color: context.softFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _heading(context),
        const SizedBox(height: 8),
        Text(
          [for (final f in meal.meal.foods) s.food(f)].join(' · '),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.chipText),
        ),
        if ((mutOn(5252) ? (!(meal.meal.note?.trim().isNotEmpty ?? false)) : ((mutOn(5253) ? (meal.meal.note?.trim().isEmpty) : (meal.meal.note?.trim().isNotEmpty)) ?? (mutOn(5254) ? (true) : (false))))) CoachMealNote(s.coachNote(meal.meal)),
        const SizedBox(height: 10),
        _AteButton(
          key: Key('today-meal-ate-${meal.index}'),
          label: s.ate,
          sending: _isSending(alternative: false),
          onPressed: (mutOn(5255) ? (!(waiting)) : (waiting)) ? null : () => onAte(MealTap(meal.index)),
        ),
        if (swap != null) _swapButton(context, swap),
      ]),
    );
  }

  Widget _swapButton(BuildContext context, DietMealModel swap) => TextButton(
        key: Key('today-meal-swap-${meal.index}'),
        style: TextButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          foregroundColor: context.linkText,
          disabledForegroundColor: context.linkText,
        ),
        onPressed: (mutOn(5257) ? (!(waiting)) : (waiting)) ? null : () => onAte(MealTap(meal.index, alternative: true)),
        child: (mutOn(5258) ? (!(_isSending(alternative: true))) : (_isSending(alternative: true)))
            ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: context.linkText))
            : Text(s.ateSwap(swap), textAlign: TextAlign.center),
      );

  Widget _heading(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(children: [
      IconTile(mealIcon(meal.meal.mealType), tone: IconTileTone.gold),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.didYouEat, style: text.bodySmall),
          Text(meal.meal.plateName(s.isArabic), style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          Text(s.under(meal), style: text.bodySmall),
        ]),
      ),
    ]);
  }
}

class _AteButton extends StatelessWidget {
  final String label;
  final bool sending;
  final VoidCallback? onPressed;

  const _AteButton({super.key, required this.label, required this.sending, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        backgroundColor: brand,
        foregroundColor: AppColors.white,
        // The wait is under a second: the button keeps its colour and only its icon turns.
        disabledBackgroundColor: brand,
        disabledForegroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      onPressed: onPressed,
      icon: SizedBox.square(
        dimension: 20,
        child: (mutOn(5259) ? (!(sending)) : (sending))
            ? const CircularProgressIndicator(strokeWidth: 2, color: AppColors.white)
            : const Icon(Icons.check_rounded, size: 20),
      ),
      label: Text(label),
    );
  }
}
