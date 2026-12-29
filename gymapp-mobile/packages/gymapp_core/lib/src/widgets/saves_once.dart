import 'package:flutter/material.dart';

/// For a sheet, a dialog or a page with a save button. On a slow connection people press twice,
/// press back or touch beside the sheet: the save goes out once, the sheet waits for its answer,
/// and when it closes it closes itself, never the page under it (which left a black screen).
///
///     void _save() => saveOnce(() async { await send(); closeSelf(result); });
///     Widget build(context) => staysWhileSaving(…);
mixin SavesOnce<T extends StatefulWidget> on State<T> {
  bool _saving = false;

  /// A save is on its way: the button shows it is busy.
  bool get isSaving => _saving;

  /// Runs [save], unless one is still running: a second tap can land before the button turns grey.
  Future<void> saveOnce(Future<void> Function() save) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await save();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Closes this sheet or page, handing [result] to who opened it. Does nothing when it is already
  /// gone or on its way out.
  void closeSelf([Object? result]) {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isActive) return;
    final navigator = Navigator.of(context);
    // Something this page opened may still be on top of it.
    if (route != null && !route.isCurrent) navigator.popUntil((open) => open == route);
    navigator.pop(result);
  }

  /// Back, a touch beside the sheet and a pull down wait until the save has its answer.
  Widget staysWhileSaving(Widget child) => PopScope(
        canPop: !_saving,
        child: GestureDetector(onVerticalDragStart: _saving ? (_) {} : null, child: child),
      );
}
