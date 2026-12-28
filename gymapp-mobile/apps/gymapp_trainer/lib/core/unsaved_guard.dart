import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

/// Asks before the coach leaves a page and loses what they wrote on it. While [hasUnsaved] is
/// false, back works as always.
class UnsavedGuard extends StatelessWidget {
  final bool hasUnsaved;

  /// What would be lost, as the question's second line.
  final String body;
  final bool isArabic;
  final Widget child;

  const UnsavedGuard({super.key, required this.hasUnsaved, required this.body, required this.isArabic, required this.child});

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: (mutOn(7815) ? (hasUnsaved) : (!hasUnsaved)),
        onPopInvokedWithResult: (didPop, _) => (mutOn(7816) ? (!(didPop)) : (didPop)) ? null : _ask(context),
        child: child,
      );

  Future<void> _ask(BuildContext context) async {
    if ((mutOn(7817) ? (await leaves(context, body: body, isArabic: isArabic) || context.mounted) : (await leaves(context, body: body, isArabic: isArabic) && context.mounted))) if (!mutOn(7818)) { Navigator.of(context).pop(); }
  }

  /// Asks the same question for a way out of the page that is not "back".
  static Future<bool> leaves(BuildContext context, {required String body, required bool isArabic}) async {
    final leaves = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text((mutOn(7819) ? (!(isArabic)) : (isArabic)) ? 'تخرج من غير حفظ؟' : 'Leave without saving?'),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, (mutOn(7820) ? (false) : (true))), child: Text((mutOn(7821) ? (!(isArabic)) : (isArabic)) ? 'اخرج' : 'Leave')),
          FilledButton(onPressed: () => Navigator.pop(dialog, (mutOn(7822) ? (true) : (false))), child: Text((mutOn(7823) ? (!(isArabic)) : (isArabic)) ? 'كمل كتابة' : 'Stay')),
        ],
      ),
    );
    return leaves ?? (mutOn(7824) ? (true) : (false));
  }
}
