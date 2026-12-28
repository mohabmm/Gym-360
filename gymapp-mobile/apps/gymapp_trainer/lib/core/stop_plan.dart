import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Arabic / English copy of stopping a client's plan: what they train by, or what they eat by.
class StopPlanStrings {
  final bool isArabic;
  final bool isFood;

  const StopPlanStrings.training(this.isArabic) : isFood = false;
  const StopPlanStrings.food(this.isArabic) : isFood = true;

  String _t(String ar, String en) => isArabic ? ar : en;

  String get stop => _t('وقّف الخطة', 'Stop the plan');
  String get title => isFood ? _t('توقّف خطة الأكل؟', 'Stop the food plan?') : _t('توقّف خطة التمرين؟', 'Stop the training plan?');
  String get body => _t(
        'هتختفي من عند العميل ومش هيبقى فيه خطة غيرها. اللي اتعمل منها هيفضل متسجل.',
        'It goes from the client’s app, with no plan in its place. What was done of it stays recorded.',
      );
  String get stopped => _t('الخطة وقفت', 'The plan is stopped');
  String get notStopped => _t('الخطة ماوقفتش. جرّب تاني', 'The plan is not stopped. Try again');
}

/// Asks first, then runs [stop] and says how it went.
Future<void> askToStopPlan(BuildContext context, StopPlanStrings s, Future<void> Function() stop) async {
  final messenger = ScaffoldMessenger.of(context);
  if (await _isSure(context, s) != true) return;
  try {
    await stop();
    messenger.showSnackBar(SnackBar(content: Text(s.stopped)));
  } on ApiException {
    messenger.showSnackBar(SnackBar(content: Text(s.notStopped)));
  }
}

Future<bool?> _isSure(BuildContext context, StopPlanStrings s) => showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(s.title),
        content: Text(s.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(MaterialLocalizations.of(dialog).cancelButtonLabel),
          ),
          FilledButton(
            key: const ValueKey('stop-plan-yes'),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(s.stop),
          ),
        ],
      ),
    );
