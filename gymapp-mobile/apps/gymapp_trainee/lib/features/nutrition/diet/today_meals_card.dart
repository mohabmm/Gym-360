import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/last_data.dart';
import '../../../core/router.dart';
import 'diet_providers.dart';
import 'meal_ticker.dart';
import 'today_meal_tiles.dart';
import 'today_meals_strings.dart';

/// Home card «أكل النهارده»: the meal whose turn it is, open with its amounts and one button that
/// logs it, and the rest of the day as lines. The coach sees the ticks before the next session.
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
              : _Card(key: ValueKey((today.planId, today.date)), today: today, s: TodayMealsStrings(isArabic)),
          orElse: () => const SizedBox.shrink(),
        );
  }
}

class _Card extends ConsumerStatefulWidget {
  final TodayMealsModel today;
  final TodayMealsStrings s;

  const _Card({super.key, required this.today, required this.s});

  @override
  ConsumerState<_Card> createState() => _CardState();
}

class _CardState extends ConsumerState<_Card> {
  /// Up to this many meals the whole day fits in the card; with more, the eaten ones fold.
  static const _mealsShownWhole = 3;

  /// The meal the member opened out of its turn, or just took back.
  int? _opened;
  bool _showEaten = false;

  /// What was tapped, from the tap until the day is loaded with it.
  MealTap? _tapped;

  /// The day on the phone when these meals were loaded.
  DateTime _loadedOn = DateUtils.dateOnly(DateTime.now());

  @override
  void didUpdateWidget(_Card old) {
    super.didUpdateWidget(old);
    if (!identical(old.today, widget.today)) _loadedOn = DateUtils.dateOnly(DateTime.now());
  }

  TodayMealsModel get _today => widget.today;

  TodayMealModel? get _open {
    final picked = _today.meals.where((m) => m.index == _opened && !m.done).firstOrNull;
    return picked ?? _today.next;
  }

  List<TodayMealModel> get _eaten => [for (final m in _today.meals) if (m.done) m];

  bool get _folds => _today.meals.length > _mealsShownWhole && _eaten.length > 1;

  MealTicker get _ticker => MealTicker(
        planId: _today.planId,
        actions: ref.read(dietActionsProvider),
        messenger: ScaffoldMessenger.of(context),
        s: widget.s,
        // The meal opens again, to log the right one of the two or to leave it for later.
        onTakenBack: (index) => mounted ? setState(() => _opened = index) : null,
      );

  /// A card left open past midnight shows yesterday's meals: the tap loads today's instead.
  bool _isNewDay() {
    if (_loadedOn == DateUtils.dateOnly(DateTime.now())) return false;
    ref.invalidate(todayMealsProvider);
    return true;
  }

  Future<void> _ate(MealTap tap) async {
    if (_isNewDay()) return;
    setState(() => _tapped = tap);
    final logged = await _ticker.ate(tap.index, alternative: tap.alternative);
    if (logged) HapticFeedback.lightImpact();
    if (mounted) await _todayLoaded();
    if (mounted) setState(() => _tapped = null);
  }

  /// The meal keeps showing the wait until the day arrives with it, or the load fails.
  Future<void> _todayLoaded() async {
    try {
      await ref.read(todayMealsProvider.future);
    } on ApiException {
      // The card keeps the day it had; the buttons work again.
    }
  }

  void _takeBack(int index) {
    if (!_isNewDay()) _ticker.undo(index);
  }

  @override
  Widget build(BuildContext context) {
    // A reload nobody asked for (coming back to the app) keeps the buttons working.
    final waiting = ref.watch(mealTickBusyProvider) || _tapped != null;
    return AppCard(
      key: const Key('today-meals-card'),
      child: Material(
        type: MaterialType.transparency,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Header(today: _today, s: widget.s),
          const SizedBox(height: 14),
          _DaySegments(done: _today.doneCount, meals: _today.meals.length),
          const SizedBox(height: 6),
          if (_folds) _EatenFold(text: widget.s.eatenCount(_today), isOpen: _showEaten, onTap: () => setState(() => _showEaten = !_showEaten)),
          for (final meal in _shown()) _meal(meal, waiting: waiting),
          if (_today.allDone) _FullDay(s: widget.s),
        ]),
      ),
    );
  }

  /// In the day's order; folded, the eaten ones come first, under the line that opens them.
  List<TodayMealModel> _shown() {
    if (!_folds) return _today.meals;
    return [if (_showEaten) ..._eaten, for (final m in _today.meals) if (!m.done) m];
  }

  Widget _meal(TodayMealModel meal, {required bool waiting}) {
    if (identical(meal, _open)) {
      return NextMealPanel(
        meal: meal,
        s: widget.s,
        waiting: waiting,
        tapped: _tapped,
        onAte: _ate,
      );
    }
    void tap() => meal.done ? _takeBack(meal.index) : setState(() => _opened = meal.index);
    return MealLine(meal: meal, s: widget.s, onTap: waiting ? null : tap);
  }
}

/// Opens the whole plan.
class _Header extends StatelessWidget {
  final TodayMealsModel today;
  final TodayMealsStrings s;

  const _Header({required this.today, required this.s});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        key: const Key('today-meals-open-plan'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push(AppRoutes.mealPlan),
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: _content(context)),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(children: [
        const IconTile(Icons.restaurant_rounded),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(s.progress(today), style: text.bodySmall),
          ]),
        ),
        Icon(Icons.chevron_right, color: context.mutedText),
      ]);
  }
}

/// The day in as many parts as it has meals; the eaten ones are green.
class _DaySegments extends StatelessWidget {
  final int done;
  final int meals;

  const _DaySegments({required this.done, required this.meals});

  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < meals; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 8,
              decoration: BoxDecoration(
                color: i < done ? AppColors.success : context.barTrack,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ]);
}

/// "أكلت 3 وجبات ⌄": the finished part of a long day in one line.
class _EatenFold extends StatelessWidget {
  final String text;
  final bool isOpen;
  final VoidCallback onTap;

  const _EatenFold({required this.text, required this.isOpen, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        expanded: isOpen,
        child: InkWell(
          key: const Key('today-meals-eaten'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              const SizedBox(width: 8),
              const MealMark(done: true),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
              Icon(isOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: context.mutedText),
              const SizedBox(width: 8),
            ]),
          ),
        ),
      );
}

class _FullDay extends StatelessWidget {
  final TodayMealsStrings s;

  const _FullDay({required this.s});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      key: const Key('today-meals-full-day'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: context.isDarkMode ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        Icon(Icons.verified_rounded, size: 28, color: context.goodText),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.allDone, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(s.coachFollows, style: text.bodySmall),
          ]),
        ),
      ]),
    );
  }
}
