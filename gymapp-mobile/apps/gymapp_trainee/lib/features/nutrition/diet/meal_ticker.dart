import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'diet_providers.dart';
import 'today_meal_tiles.dart';
import 'today_meals_strings.dart';

/// Sends the member's taps on one plan and tells them how each went. It keeps the messenger, so
/// the undo in the snackbar works when the card is no longer on screen.
class MealTicker {
  final String planId;
  final DietActions actions;
  final ScaffoldMessengerState messenger;
  final TodayMealsStrings s;

  /// The meal is back on the day's list, from its tick or from the snackbar.
  final void Function(int index) onTakenBack;

  const MealTicker({
    required this.planId,
    required this.actions,
    required this.messenger,
    required this.s,
    required this.onTakenBack,
  });

  /// Logs the meal, or its swap, and offers to take it back. False when it is not logged.
  Future<bool> ate(int index, {bool alternative = false}) async {
    final logged = await _run(() => actions.ate(planId, index, alternative: alternative), failed: s.failed);
    if (logged) {
      _say(SnackBar(
        content: Text(s.ticked),
        // Gone after a few seconds: a late undo could take back another day's meal.
        persist: false,
        action: SnackBarAction(label: s.undo, onPressed: () => undo(index)),
      ));
    }
    return logged;
  }

  Future<void> undo(int index) async {
    if (await _run(() => actions.undo(planId, index), failed: s.undoFailed)) onTakenBack(index);
  }

  /// Whether [action] went through; the member is told when the server said no.
  Future<bool> _run(Future<bool> Function() action, {required String failed}) async {
    try {
      return await action();
    } on ApiException catch (e) {
      _say(SnackBar(content: Text(e.statusCode == 409 ? s.planChanged : failed)));
      return false;
    }
  }

  /// In place of what is said now: "logged" about breakfast must not hide that lunch failed.
  void _say(SnackBar bar) => messenger
    ..clearSnackBars()
    ..showSnackBar(bar);
}

/// Ticking today's meals from a widget that shows them: the home card and the plan page.
mixin TicksMeals<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  TodayMealsModel get today;
  TodayMealsStrings get tickStrings;

  /// The meal at [index] is back on the day's list.
  void onTakenBack(int index) {}

  /// What was tapped, from the tap until the day is loaded with it.
  MealTap? tapped;

  TodayMealsModel? _seen;
  DateTime _seenOn = DateUtils.dateOnly(DateTime.now());

  /// Whether the buttons wait. A reload nobody asked for (coming back to the app) keeps them
  /// working. Called from `build`, where the day on the phone when these meals came is noted too.
  bool watchTicks() {
    if (!identical(_seen, today)) {
      _seen = today;
      _seenOn = DateUtils.dateOnly(DateTime.now());
    }
    return ref.watch(mealTickBusyProvider) || tapped != null;
  }

  /// Meals left open past midnight are yesterday's: the tap loads today's instead.
  bool _isNewDay() {
    if (_seenOn == DateUtils.dateOnly(DateTime.now())) return false;
    ref.invalidate(todayMealsProvider);
    return true;
  }

  MealTicker get _ticker => MealTicker(
        planId: today.planId,
        actions: ref.read(dietActionsProvider),
        messenger: ScaffoldMessenger.of(context),
        s: tickStrings,
        onTakenBack: (index) => mounted ? onTakenBack(index) : null,
      );

  Future<void> ate(MealTap tap) async {
    if (_isNewDay()) return;
    setState(() => tapped = tap);
    final logged = await _ticker.ate(tap.index, alternative: tap.alternative);
    if (logged) HapticFeedback.lightImpact();
    if (mounted) await _todayLoaded();
    if (mounted) setState(() => tapped = null);
  }

  /// The meal keeps showing the wait until the day arrives with it, or the load fails.
  Future<void> _todayLoaded() async {
    try {
      await ref.read(todayMealsProvider.future);
    } on ApiException {
      // The day stays as it was; the buttons work again.
    }
  }

  void takeBack(int index) {
    if (!_isNewDay()) _ticker.undo(index);
  }
}
