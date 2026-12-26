import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'diet_providers.dart';
import 'meal_plan_strings.dart';
import 'meal_ticker.dart';
import 'plan_meal_card.dart';
import 'today_meals_strings.dart';

/// The coach's plan: the daily target, the week, and the open day's meals. Today's can be ticked here
/// as on the home card.
class MealPlanView extends ConsumerStatefulWidget {
  final DietPlanModel plan;
  final MealPlanStrings s;

  const MealPlanView({super.key, required this.plan, required this.s});

  @override
  ConsumerState<MealPlanView> createState() => _MealPlanViewState();
}

class _MealPlanViewState extends ConsumerState<MealPlanView> {
  int _today = DateTime.now().weekday % 7;
  late int _day = _firstDay();

  /// Pairs of plan and day that did not match and were loaded again once, so two answers that
  /// never agree do not go round in circles.
  final _reloaded = <(String, String)>{};

  @override
  void initState() {
    super.initState();
    _checkToday();
  }

  @override
  void didUpdateWidget(MealPlanView old) {
    super.didUpdateWidget(old);
    if (old.plan.id != widget.plan.id) _checkToday();
  }

  /// The home card may still hold today's meals from the plan before this one.
  void _checkToday() {
    if (_differs(ref.read(todayMealsProvider).valueOrNull)) Future.microtask(() => ref.invalidate(todayMealsProvider));
  }

  bool _differs(TodayMealsModel? today) =>
      today != null && today.planId != widget.plan.id && _reloaded.add((today.planId, widget.plan.id));

  DietDayModel? _written(int day) => widget.plan.days.where((d) => d.weekdayIndex == day && d.meals.isNotEmpty).firstOrNull;

  /// Today, or the next day that has meals.
  int _firstDay() {
    final ahead = [for (var i = 0; i < 7; i++) (_today + i) % 7];
    return ahead.firstWhere((day) => _written(day) != null, orElse: () => _today);
  }

  /// Today's meals came again: the first to know that the coach changed the plan while this page was
  /// open, or that a new day began.
  void _onToday(TodayMealsModel? today) {
    if (_differs(today)) ref.invalidate(myDietPlanProvider);
    final now = DateTime.now().weekday % 7;
    if (now == _today) return;
    final wasOnToday = _day == _today;
    _today = now;
    if (wasOnToday) setState(() => _day = _firstDay());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(todayMealsProvider, (_, today) => _onToday(today.valueOrNull));
    final s = widget.s;
    final plan = widget.plan;
    final day = _written(_day);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (plan.dailyCalories > 0 || plan.hasMacros) ...[_TargetHero(plan: plan, s: s), const SizedBox(height: 12)],
        WeekStrip(
          selected: _day,
          onPick: (day) => setState(() => _day = day),
          shortName: s.weekdayShort,
          fullName: s.weekday,
        ),
        const SizedBox(height: 8),
        Text(plan.isSameEveryDay ? s.sameEveryDay : s.mealsOf(_day), style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 10),
        if (day == null) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(s.noMealsThisDay)) else _meals(day),
      ],
    );
  }

  Widget _meals(DietDayModel day) {
    final today = ref.watch(todayMealsProvider).valueOrNull;
    if (today != null && _isTodayIn(today, day)) return _TodayInPlan(day: day, today: today, s: widget.s);
    return Column(children: [
      for (final (i, meal) in day.meals.indexed) PlanMealCard(meal: meal, swap: day.alternativeAt(i), s: widget.s),
    ]);
  }

  /// The ticks are of this plan and of this very day.
  bool _isTodayIn(TodayMealsModel today, DietDayModel day) =>
      today.planId == widget.plan.id &&
      (today.date ?? DateTime.now()).weekday % 7 == day.weekdayIndex &&
      today.meals.length == day.meals.length;
}

/// Today's meals in the plan, each with its circle.
class _TodayInPlan extends ConsumerStatefulWidget {
  final DietDayModel day;
  final TodayMealsModel today;
  final MealPlanStrings s;

  const _TodayInPlan({required this.day, required this.today, required this.s});

  @override
  ConsumerState<_TodayInPlan> createState() => _TodayInPlanState();
}

class _TodayInPlanState extends ConsumerState<_TodayInPlan> with TicksMeals {
  @override
  TodayMealsModel get today => widget.today;

  @override
  TodayMealsStrings get tickStrings => widget.s;

  @override
  Widget build(BuildContext context) {
    final waiting = watchTicks();
    return Column(children: [
      for (final meal in today.meals)
        PlanMealCard(
          meal: meal.meal,
          swap: meal.alternative,
          s: widget.s,
          tick: PlanMealTick(
            meal: meal,
            sending: tapped?.index == meal.index,
            onAte: waiting ? null : ate,
            onTakeBack: waiting ? null : () => takeBack(meal.index),
          ),
        ),
    ]);
  }
}

/// The day's calories and macros on the navy.
class _TargetHero extends StatelessWidget {
  final DietPlanModel plan;
  final MealPlanStrings s;

  const _TargetHero({required this.plan, required this.s});

  @override
  Widget build(BuildContext context) => NavyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.targetInDay, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: NavyCard.quiet)),
          if (plan.dailyCalories > 0) NavyNumber('${plan.dailyCalories}', s.kcalUnit),
          if (plan.hasMacros) ...[
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (label, grams) in [(s.protein, plan.proteinGrams), (s.carbs, plan.carbsGrams), (s.fat, plan.fatGrams)])
                Expanded(child: _macro(context, label, grams)),
            ]),
          ],
        ]),
      );

  Widget _macro(BuildContext context, String label, int grams) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.grams(grams), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.white)),
      Text(label, style: text.bodySmall?.copyWith(color: NavyCard.quiet)),
    ]);
  }
}
