import 'package:flutter/material.dart';

/// Asks before the coach leaves a page and loses what they wrote on it. While [hasUnsaved] is
/// false, back works as always.
class UnsavedGuard extends StatelessWidget {
  final bool hasUnsaved;

  /// What would be lost, as the question's second line.
  final String body;
  final bool isArabic;
  /// The coach chose to leave without saving.
  final VoidCallback? onLeave;
  final Widget child;

  const UnsavedGuard(
      {super.key, required this.hasUnsaved, required this.body, required this.isArabic, this.onLeave, required this.child});

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !hasUnsaved,
        onPopInvokedWithResult: (didPop, _) => didPop ? null : _ask(context),
        child: child,
      );

  Future<void> _ask(BuildContext context) async {
    if (!await leaves(context, body: body, isArabic: isArabic) || !context.mounted) return;
    onLeave?.call();
    Navigator.of(context).pop();
  }

  /// Asks the same question for a way out of the page that is not "back".
  static Future<bool> leaves(BuildContext context, {required String body, required bool isArabic}) async {
    final leaves = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(isArabic ? 'تخرج من غير حفظ؟' : 'Leave without saving?'),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: Text(isArabic ? 'اخرج' : 'Leave')),
          FilledButton(onPressed: () => Navigator.pop(dialog, false), child: Text(isArabic ? 'كمل كتابة' : 'Stay')),
        ],
      ),
    );
    return leaves ?? false;
  }
}
