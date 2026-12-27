import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'record_session_strings.dart';
import 'session_time_draft.dart';

/// What the coach can do right after recording (each null when its feature is off).
class NextSteps {
  final VoidCallback? exercises;
  final VoidCallback? measurements;
  final VoidCallback? voiceNote;

  const NextSteps({this.exercises, this.measurements, this.voiceNote});
}

/// After recording: what was saved, sessions left, who confirms, and clear next steps.
class SessionRecordedSheet extends StatelessWidget {
  final RecordedSession result;
  final String clientName;
  final RecordSessionStrings strings;
  final SessionTimeDraft draft;
  final NextSteps next;

  const SessionRecordedSheet({
    super.key,
    required this.result,
    required this.clientName,
    required this.strings,
    required this.draft,
    required this.next,
  });

  /// What happened to the client's sessions. After a retry the count is left out: the server may
  /// not have taken the session off the package yet.
  String get _body {
    if ((mutOn(12791) ? (!(result.alreadyLogged)) : (result.alreadyLogged))) return strings.alreadyBody;
    final sessions = (mutOn(12792) ? (!(result.savedByEarlierTry)) : (result.savedByEarlierTry)) ? strings.savedOnce : strings.left(result.remaining);
    return '$sessions · ${strings.willConfirm(clientName)}';
  }

  void _go(BuildContext context, VoidCallback action) {
    if (!mutOn(12793)) { Navigator.of(context).pop(); }
    if (!mutOn(12794)) { action(); }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final at = result.startAt;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        // Scrolls when the three next steps and large text do not fit a short phone.
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: (mutOn(12795) ? (MainAxisSize.max) : (MainAxisSize.min)),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text((mutOn(12796) ? (!(result.alreadyLogged)) : (result.alreadyLogged)) ? strings.alreadyTitle : strings.recordedTitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (at != null)
                Text(strings.recordedAt(context, at, draft), textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 4),
              Text(
                _body,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              if (next.exercises case final go?)
                FilledButton.icon(
                  key: const ValueKey('next-exercises'),
                  onPressed: () => _go(context, go),
                  icon: const Icon(Icons.fitness_center),
                  label: Text(strings.recordExercises),
                ),
              if (next.measurements case final go?) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const ValueKey('next-measurements'),
                  onPressed: () => _go(context, go),
                  icon: const Icon(Icons.straighten),
                  label: Text(strings.recordMeasurements),
                ),
              ],
              if (next.voiceNote case final go?) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const ValueKey('next-voice-note'),
                  onPressed: () => _go(context, go),
                  icon: const Icon(Icons.mic_none),
                  label: Text(VoiceNoteStrings.of(context).recordTitle),
                ),
              ],
              const SizedBox(height: 8),
              TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(strings.done)),
            ],
          ),
        ),
      ),
    );
  }
}
