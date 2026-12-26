import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/router.dart';
import 'diet_providers.dart';
import '../../../core/last_data.dart';

/// Home card «أكل النهارده»: today's meals of the coach's diet with a one-tap tick, so the
/// member opens the app every day; the coach sees the ticks before the next session.
/// Renders nothing until the coach gives a diet.
class TodayMealsCard extends ConsumerWidget {
  const TodayMealsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return ref.watch(todayMealsProvider).maybeWhen(
          skipError: ref.watch(keepLastDataProvider),
          data: (today) => today == null || today.meals.isEmpty
              ? const SizedBox.shrink()
              : _Card(today: today, s: _Strings(isArabic)),
          orElse: () => const SizedBox.shrink(),
        );
  }
}

class _Strings extends DietStrings {
  const _Strings(super.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  static const _meals = ArabicNoun(one: 'وجبة واحدة', two: 'وجبتين', few: 'وجبات', many: 'وجبة');

  String get title => _t('أكل النهارده', "Today's meals");
  String get ate => _t('أكلتها ✓', 'Ate it ✓');
  String get ateSwap => _t('أكلت البديل', 'Ate the swap');
  String get allDone => _t('برافو! يوم كامل على الخطة 💪', 'Well done! A full day on plan 💪');
  String get coachFollows => _t('الكابتن بيتابع معاك في الحصة الجاية', 'Your coach follows up at your next session');
  String get undo => _t('تراجع', 'Undo');
  String get ticked => _t('اتسجلت، بالهنا والشفا', 'Logged. Enjoy!');
  String get failed => _t('ماتسجلتش، جرّب تاني', "Not logged. Try again.");

  /// Meals and calories, or meals only when the coach set no target.
  String progress(TodayMealsModel t) => [
        _t('${t.doneCount} من ${_meals.of(t.meals.length)}', '${t.doneCount} of ${t.meals.length} meals'),
        if (t.hasTarget) _t('${t.eatenCalories} من ${t.targetCalories} سعرة', '${t.eatenCalories} of ${t.targetCalories} kcal'),
      ].join(' · ');
}

class _Card extends ConsumerWidget {
  final TodayMealsModel today;
  final _Strings s;

  const _Card({required this.today, required this.s});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return AppCard(
      key: const Key('today-meals-card'),
      onTap: () => context.push(AppRoutes.mealPlan),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.restaurant_rounded, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text(today.planName, style: theme.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: today.progress,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
        const SizedBox(height: 6),
        Text(today.allDone ? s.allDone : s.progress(today), style: theme.textTheme.bodySmall),
        const SizedBox(height: 4),
        for (final meal in today.meals) _MealRow(meal: meal, s: s),
        const SizedBox(height: 6),
        Text(s.coachFollows, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ]),
    );
  }
}

class _MealRow extends ConsumerWidget {
  final TodayMealModel meal;
  final _Strings s;

  const _MealRow({required this.meal, required this.s});

  Future<void> _ate(BuildContext context, WidgetRef ref, {bool alternative = false}) => _run(context, () async {
        final actions = ref.read(dietActionsProvider);
        final messenger = ScaffoldMessenger.of(context);
        await actions.ate(meal.index, alternative: alternative);
        messenger
          ..clearSnackBars()
          ..showSnackBar(SnackBar(
            content: Text(s.ticked),
            action: SnackBarAction(label: s.undo, onPressed: () => _undo(messenger, actions)),
          ));
      });

  /// Works from the snackbar too, when this row is no longer on screen.
  Future<void> _undo(ScaffoldMessengerState messenger, DietActions actions) async {
    try {
      await actions.undo(meal.index);
    } on ApiException {
      messenger.showSnackBar(SnackBar(content: Text(s.failed)));
    }
  }

  Future<void> _run(BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } on ApiException {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.failed)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = meal.meal;
    final note = m.note?.trim() ?? '';
    return ListTile(
      key: Key('today-meal-${meal.index}'),
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: _mark(context, ref),
      title: Text(m.displayName(s.isArabic), maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text([s.mealType(m.mealType), if (m.calories > 0) s.kcal(m.calories), if (note.isNotEmpty) note].join(' · ')),
      trailing: meal.done ? null : _tick(context, ref),
    );
  }

  /// The tick itself; on an eaten meal it can be tapped to take it back.
  Widget _mark(BuildContext context, WidgetRef ref) {
    if (!meal.done) return Icon(Icons.radio_button_unchecked, color: Theme.of(context).colorScheme.outline);
    return IconButton(
      key: Key('today-meal-undo-${meal.index}'),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 24, minHeight: 40),
      tooltip: s.undo,
      icon: Icon(Icons.check_circle, color: Colors.green.shade600),
      onPressed: () => _undo(ScaffoldMessenger.of(context), ref.read(dietActionsProvider)),
    );
  }

  /// One tap logs the meal; with a swap the member first says which of the two they ate.
  Widget _tick(BuildContext context, WidgetRef ref) {
    final swap = meal.alternative;
    final key = Key('today-meal-ate-${meal.index}');
    if (swap == null) {
      return IconButton(key: key, tooltip: s.ate, icon: const Icon(Icons.check), onPressed: () => _ate(context, ref));
    }
    return PopupMenuButton<bool>(
      key: key,
      tooltip: s.ate,
      icon: const Icon(Icons.check),
      onSelected: (alternative) => _ate(context, ref, alternative: alternative),
      itemBuilder: (_) => [
        PopupMenuItem(value: false, child: Text(s.ate)),
        PopupMenuItem(value: true, child: Text('${s.ateSwap}: ${swap.displayName(s.isArabic)}')),
      ],
    );
  }
}
