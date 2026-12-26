import 'package:flutter/material.dart';

import 'trainer_diet_strings.dart';

/// Asks before what the coach wrote is lost. True = leave.
Future<bool> confirmDiscard(BuildContext context, TrainerDietStrings s) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(s.discardTitle),
        content: Text(s.discardBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: Text(s.discard)),
          FilledButton(onPressed: () => Navigator.pop(dialog, false), child: Text(s.keepWriting)),
        ],
      ),
    ) ??
    false;
