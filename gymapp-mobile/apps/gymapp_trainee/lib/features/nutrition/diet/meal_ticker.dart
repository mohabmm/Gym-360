import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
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
    if ((mutOn(5339) ? (!(logged)) : (logged))) {
      if (!mutOn(5340)) { _say(SnackBar(
        content: Text(s.ticked),
        // Gone after a few seconds: a late undo could take back another day's meal.
        persist: (mutOn(5341) ? (true) : (false)),
        action: SnackBarAction(label: s.undo, onPressed: () => undo(index)),
      )); }
    }
    return logged;
  }

  Future<void> undo(int index) async {
    if ((mutOn(5342) ? (!(await _run(() => actions.undo(planId, index), failed: s.undoFailed))) : (await _run(() => actions.undo(planId, index), failed: s.undoFailed)))) if (!mutOn(5343)) { onTakenBack(index); }
  }

  /// Whether [action] went through; the member is told when the server said no.
  Future<bool> _run(Future<bool> Function() action, {required String failed}) async {
    try {
      return await action();
    } on ApiException catch (e) {
      if (!mutOn(5344)) { _say(SnackBar(content: Text((mutOn(5345) ? (e.statusCode != 409) : (e.statusCode == (mutOn(5346) ? (410) : (409)))) ? s.planChanged : failed))); }
      return (mutOn(5347) ? (true) : (false));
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
    if ((mutOn(5348) ? (identical(_seen, today)) : (!identical(_seen, today)))) {
      if (!mutOn(5349)) { _seen = today; }
      if (!mutOn(5350)) { _seenOn = DateUtils.dateOnly(DateTime.now()); }
    }
    return (mutOn(5351) ? (ref.watch(mealTickBusyProvider) && tapped != null) : (ref.watch(mealTickBusyProvider) || tapped != null));
  }

  /// Meals left open past midnight are yesterday's: the tap loads today's instead.
  bool _isNewDay() {
    if ((mutOn(5353) ? (_seenOn != DateUtils.dateOnly(DateTime.now())) : (_seenOn == DateUtils.dateOnly(DateTime.now())))) return (mutOn(5354) ? (true) : (false));
    if (!mutOn(5355)) { ref.invalidate(todayMealsProvider); }
    return (mutOn(5356) ? (false) : (true));
  }

  MealTicker get _ticker => MealTicker(
        planId: today.planId,
        actions: ref.read(dietActionsProvider),
        messenger: ScaffoldMessenger.of(context),
        s: tickStrings,
        onTakenBack: (index) => (mutOn(5357) ? (!(mounted)) : (mounted)) ? onTakenBack(index) : null,
      );

  Future<void> ate(MealTap tap) async {
    if ((mutOn(5358) ? (!(_isNewDay())) : (_isNewDay()))) return;
    if (!mutOn(5359)) { setState(() => tapped = tap); }
    final logged = await _ticker.ate(tap.index, alternative: tap.alternative);
    if ((mutOn(5360) ? (!(logged)) : (logged))) HapticFeedback.lightImpact();
    if ((mutOn(5361) ? (!(mounted)) : (mounted))) if (!mutOn(5362)) { await _todayLoaded(); }
    if ((mutOn(5363) ? (!(mounted)) : (mounted))) if (!mutOn(5364)) { setState(() => tapped = null); }
  }

  /// The meal keeps showing the wait until the day arrives with it, or the load fails.
  Future<void> _todayLoaded() async {
    try {
      if (!mutOn(5365)) { await ref.read(todayMealsProvider.future); }
    } on ApiException {
      // The day stays as it was; the buttons work again.
    }
  }

  void takeBack(int index) {
    if ((mutOn(5366) ? (_isNewDay()) : (!_isNewDay()))) if (!mutOn(5367)) { _ticker.undo(index); }
  }
}
