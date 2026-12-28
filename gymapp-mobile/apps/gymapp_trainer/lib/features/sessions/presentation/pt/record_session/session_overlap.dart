import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'record_session_strings.dart';

/// The server did not record: the client already has a session at that time.
bool isSessionOverlap(ApiException e) => (e.errorCode ?? '').contains('QuickLog.Overlaps');

/// "A session at 8:00 PM is already recorded. Record another one?" True when the coach says yes.
Future<bool> askAboutOverlap(BuildContext context, ApiException refusal, {required RecordSessionStrings strings}) async {
  final another = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(strings.overlapTitle(_startOf(context, refusal))),
      content: Text(strings.overlapBody),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(strings.overlapNo)),
        FilledButton(
          key: const ValueKey('record-another'),
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(strings.overlapYes),
        ),
      ],
    ),
  );
  return another ?? false;
}

/// When the session already recorded began, as a clock reads it; null when the server did not say.
String? _startOf(BuildContext context, ApiException refusal) {
  final parts = '${refusal.details?['startTime'] ?? ''}'.split(':').map(int.tryParse).toList();
  if (parts.length < 2 || parts[0] == null || parts[1] == null) return null;
  return TimeOfDay(hour: parts[0]!, minute: parts[1]!).format(context);
}
