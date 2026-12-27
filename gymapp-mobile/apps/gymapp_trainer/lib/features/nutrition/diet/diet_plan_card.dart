import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'client_diet_strings.dart';
import 'diet_draft.dart';

/// The plan the client follows: its target, today's meals open, and the whole plan one tap away.
class DietPlanCard extends StatelessWidget {
  final DietPlanModel plan;
  final ClientDietStrings s;
  final VoidCallback onEdit;

  /// Gives another plan in its place.
  final VoidCallback onReplace;

  /// Keeps its meals as a template of the coach's own.
  final VoidCallback onKeepAsTemplate;

  const DietPlanCard({
    super.key,
    required this.plan,
    required this.s,
    required this.onEdit,
    required this.onReplace,
    required this.onKeepAsTemplate,
  });

  @override
  Widget build(BuildContext context) => AppCard(
        child: Material(
          type: MaterialType.transparency,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _heading(context),
            const SizedBox(height: 8),
            _TodayMeals(plan: plan, s: s),
            _WholePlan(draft: DietDraft.fromPlan(plan), s: s),
          ]),
        ),
      );

  Widget _heading(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final target = s.planTarget(plan);
    return Row(children: [
      const IconTile(Icons.restaurant_menu_rounded),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            plan.displayName(s.isArabic),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          if ((mutOn(9319) ? (!(target.isNotEmpty)) : mutOn(9320) ? (target.isEmpty) : (target.isNotEmpty))) Text(target, style: text.bodySmall),
        ]),
      ),
      _edit(context),
      PopupMenuButton<VoidCallback>(
        key: const Key('client-diet-more'),
        icon: Icon(Icons.more_vert_rounded, color: context.mutedText),
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          PopupMenuItem(value: onReplace, child: Text(s.newDiet)),
          PopupMenuItem(value: onKeepAsTemplate, child: Text(s.keepAsTemplate)),
        ],
      ),
    ]);
  }

  /// With its word; only the pencil where the screen is small or the text large, to leave the
  /// plan's name room to be read.
  Widget _edit(BuildContext context) {
    const key = Key('client-diet-edit');
    const icon = Icon(Icons.edit_rounded, size: 18);
    final room = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1);
    if ((mutOn(9321) ? (room <= 340) : mutOn(9322) ? (room >= 340) : (room < 340))) return IconButton(key: key, tooltip: s.editDiet, color: context.linkText, onPressed: onEdit, icon: icon);
    return TextButton.icon(
      key: key,
      style: TextButton.styleFrom(foregroundColor: context.linkText, padding: const EdgeInsets.symmetric(horizontal: 8)),
      onPressed: onEdit,
      icon: icon,
      label: Text(s.edit),
    );
  }
}

/// A titled part of the card that opens and closes.
class _Fold extends StatelessWidget {
  final String title;
  final bool open;
  final List<Widget> children;

  const _Fold({super.key, required this.title, this.open = false, required this.children});

  @override
  Widget build(BuildContext context) => ExpansionTile(
        initiallyExpanded: open,
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        shape: const Border(),
        collapsedShape: const Border(),
        textColor: Theme.of(context).colorScheme.onSurface,
        iconColor: context.mutedText,
        collapsedIconColor: context.mutedText,
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        children: children,
      );
}

/// "غدا · فراخ ورز وسلطة · 850", one line a meal.
class _TodayMeals extends StatelessWidget {
  final DietPlanModel plan;
  final ClientDietStrings s;

  const _TodayMeals({required this.plan, required this.s});

  @override
  Widget build(BuildContext context) {
    final today = (mutOn(9323) ? (plan.days.where((d) => d.weekdayIndex == DateTime.now().weekday % 7).lastOrNull) : (plan.days.where((d) => (mutOn(9324) ? (d.weekdayIndex != DateTime.now().weekday % 7) : (d.weekdayIndex == DateTime.now().weekday % 7))).firstOrNull));
    final text = Theme.of(context).textTheme;
    return _Fold(
      key: const Key('client-diet-today'),
      title: s.todayMeals,
      open: true,
      children: [
        if (today == null || (mutOn(9327) ? (today.meals.isNotEmpty) : (today.meals.isEmpty))) Text(s.noMealsToday, style: text.bodySmall),
        for (final meal in today?.meals ?? const <DietMealModel>[])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Flexible(flex: 2, fit: FlexFit.tight, child: Text(s.slot(meal), style: text.bodySmall)),
              Flexible(flex: 7, fit: FlexFit.tight, child: Text(meal.plateName(s.isArabic), style: text.bodyMedium)),
              const SizedBox(width: 8),
              if ((mutOn(9328) ? (meal.calories >= 0) : mutOn(9329) ? (meal.calories <= 0) : (meal.calories > 0))) Text('${(mutOn(9330) ? (meal.calories.floor()) : (meal.calories.round()))}', style: text.titleMedium),
            ]),
          ),
      ],
    );
  }
}

/// Every meal with its days, foods and amounts, closed until the coach asks for it.
class _WholePlan extends StatelessWidget {
  final DietDraft draft;
  final ClientDietStrings s;

  const _WholePlan({required this.draft, required this.s});

  @override
  Widget build(BuildContext context) {
    if ((mutOn(9331) ? (!(draft.meals.isEmpty)) : mutOn(9332) ? (draft.meals.isNotEmpty) : (draft.meals.isEmpty))) return const SizedBox.shrink();
    return _Fold(
      key: const Key('client-diet-meals'),
      title: s.planMeals,
      children: [
        for (final meal in draft.meals)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(s.mealLine(meal, everyDay: draft.isEveryDay)),
            subtitle: Text([for (final f in meal.plate.foods) s.food(f)].join(' · ')),
          ),
      ],
    );
  }
}
