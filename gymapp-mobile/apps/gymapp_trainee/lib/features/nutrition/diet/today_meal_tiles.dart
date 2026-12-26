import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'today_meals_strings.dart';

/// A meal as one line: a green tick to take back once eaten, or an empty circle that opens it.
/// The circle does not log anything: only the button that says so does.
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
        _mark(name),
        const SizedBox(width: 4),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium?.copyWith(color: meal.done ? text.bodySmall?.color : null)),
            Text(s.under(meal), style: text.bodySmall),
          ]),
        ),
      ]),
    );
    // An eaten meal is taken back from its tick only, so a stray tap on its name changes nothing.
    return meal.done ? line : InkWell(borderRadius: BorderRadius.circular(12), onTap: onTap, child: line);
  }

  Widget _mark(String name) => IconButton(
        key: Key('today-meal-${meal.done ? 'undo' : 'open'}-${meal.index}'),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        tooltip: meal.done ? s.takeBack(name) : s.open(name),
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
          color: done ? AppColors.success : null,
          border: Border.all(color: done ? AppColors.success : context.mutedText, width: 2),
        ),
        child: done ? const Icon(Icons.check_rounded, size: 18, color: AppColors.white) : null,
      );
}

/// The meal whose turn it is: what is on the plate with its amounts, and the button that logs it.
class NextMealPanel extends StatelessWidget {
  final TodayMealModel meal;
  final TodayMealsStrings s;

  /// A tick is on its way: the buttons wait.
  final bool waiting;
  final void Function({bool alternative}) onAte;

  const NextMealPanel({super.key, required this.meal, required this.s, required this.waiting, required this.onAte});

  @override
  Widget build(BuildContext context) {
    final swap = meal.alternative;
    final note = meal.meal.note?.trim() ?? '';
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
        if (note.isNotEmpty) CoachMealNote(s.coachNote(note)),
        const SizedBox(height: 10),
        _AteButton(key: Key('today-meal-ate-${meal.index}'), label: s.ate, waiting: waiting, onPressed: onAte),
        if (swap != null)
          TextButton(
            key: Key('today-meal-swap-${meal.index}'),
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              foregroundColor: context.linkText,
            ),
            onPressed: waiting ? null : () => onAte(alternative: true),
            child: Text(s.ateSwap(swap), textAlign: TextAlign.center),
          ),
      ]),
    );
  }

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
  final bool waiting;
  final VoidCallback onPressed;

  const _AteButton({super.key, required this.label, required this.waiting, required this.onPressed});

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
      onPressed: waiting ? null : onPressed,
      icon: SizedBox.square(
        dimension: 20,
        child: waiting
            ? const CircularProgressIndicator(strokeWidth: 2, color: AppColors.white)
            : const Icon(Icons.check_rounded, size: 20),
      ),
      label: Text(label),
    );
  }
}
