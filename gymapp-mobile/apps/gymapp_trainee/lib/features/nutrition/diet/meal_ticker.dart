import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'diet_providers.dart';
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

  /// Logs the meal, or its swap, and offers to take it back.
  Future<bool> ate(int index, {bool alternative = false}) async {
    final logged = await _run(() => actions.ate(planId, index, alternative: alternative));
    if (!logged) return false;
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(s.ticked),
        // Gone after a few seconds: a late undo could take back another day's meal.
        persist: false,
        action: SnackBarAction(label: s.undo, onPressed: () => undo(index)),
      ));
    return true;
  }

  Future<void> undo(int index) async {
    if (await _run(() => actions.undo(planId, index))) onTakenBack(index);
  }

  /// Whether [action] went through; the member is told when it did not.
  Future<bool> _run(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.statusCode == 409 ? s.planChanged : s.failed)));
      return false;
    }
  }
}
