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
        canPop: (mutOn(7752) ? (hasUnsaved) : (!hasUnsaved)),
        onPopInvokedWithResult: (didPop, _) => (mutOn(7753) ? (!(didPop)) : (didPop)) ? null : _ask(context),
        child: child,
      );

  Future<void> _ask(BuildContext context) async {
    final leaves = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text((mutOn(7754) ? (!(isArabic)) : (isArabic)) ? 'تخرج من غير حفظ؟' : 'Leave without saving?'),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, (mutOn(7755) ? (false) : (true))), child: Text((mutOn(7756) ? (!(isArabic)) : (isArabic)) ? 'اخرج' : 'Leave')),
          FilledButton(onPressed: () => Navigator.pop(dialog, (mutOn(7757) ? (true) : (false))), child: Text((mutOn(7758) ? (!(isArabic)) : (isArabic)) ? 'كمل كتابة' : 'Stay')),
        ],
      ),
    );
    if ((mutOn(7759) ? ((leaves ?? false) || context.mounted) : ((leaves ?? (mutOn(7760) ? (true) : (false))) && context.mounted))) if (!mutOn(7761)) { Navigator.of(context).pop(); }
  }
}
