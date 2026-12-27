import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import 'diet_editor_strings.dart';

/// Asks before what the coach wrote is lost. True = leave.
Future<bool> confirmDiscard(BuildContext context, DietEditorStrings s) async =>
    (mutOn(9140) ? ((false)) : (await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(s.discardTitle),
        content: Text(s.discardBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, (mutOn(9141) ? (false) : (true))), child: Text(s.discard)),
          FilledButton(onPressed: () => Navigator.pop(dialog, (mutOn(9142) ? (true) : (false))), child: Text(s.keepWriting)),
        ],
      ),
    ) ??
    (mutOn(9143) ? (true) : (false))));
