import 'package:flutter/material.dart';

import 'saving_sheet.dart';

/// For a sheet ([showSavingSheet]), a dialog or a page with a save button. On a slow connection people press twice,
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
    _tellSaving(true);
    try {
      await save();
    } finally {
      if (mounted) _tellSaving(false);
    }
  }

  void _tellSaving(bool saving) {
    SavingSheet.hold(context, saving);
    setState(() => _saving = saving);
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

  /// Back and a touch beside the sheet wait until the save has its answer; a pull down waits in a
  /// sheet opened by [showSavingSheet].
  Widget staysWhileSaving(Widget child) => PopScope(canPop: !_saving, child: child);
}
