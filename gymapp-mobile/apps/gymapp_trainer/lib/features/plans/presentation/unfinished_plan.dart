import 'dart:async';

import 'package:flutter/material.dart';

import '../data/plan_draft_box.dart';
import 'trainer_plan_strings.dart';

/// Keeps what the coach writes in the plan builder on the phone while they write, and hands it
/// back when the app was closed before they saved. A moment after the last change, and at once when
/// the app goes to the back.
class UnfinishedPlanKeeper with WidgetsBindingObserver {
  static const _pause = Duration(seconds: 1);

  final PlanDraftBox box;
  final UnfinishedPlan Function() current;
  Timer? _timer;

  UnfinishedPlanKeeper({required this.box, required this.current}) {
    WidgetsBinding.instance.addObserver(this);
  }

  void changed() {
    _timer?.cancel();
    _timer = Timer(_pause, () => box.keep(current()));
  }

  /// Saved, or thrown away by the coach.
  void forget() {
    _timer?.cancel();
    _timer = null;
    box.forget();
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _keepNow();
  }

  void _keepNow() {
    if (!(_timer?.isActive ?? false)) return;
    _timer!.cancel();
    box.keep(current());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _keepNow();
  }
}

/// "You have an unfinished plan": true to carry on with it, false to start again. It has to be
/// answered: a tap beside it must not throw the work away.
Future<bool> askUnfinishedPlan(BuildContext context, UnfinishedPlan plan, {required bool isArabic}) async {
  final s = TrainerPlanStrings(isArabic);
  final exercises = plan.draft.weeks.fold(0, (n, week) => n + week.fold(0, (m, day) => m + day.exercises.length));
  final carryOn = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialog) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(s.unfinishedTitle),
        content: Text(s.unfinished((isArabic ? plan.draft.nameAr : null) ?? plan.draft.name, exercises)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(s.startAgain)),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(s.carryOn)),
        ],
      ),
    ),
  );
  return carryOn ?? true;
}
