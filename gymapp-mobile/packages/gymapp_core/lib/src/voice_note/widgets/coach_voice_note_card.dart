import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/surface_tones.dart';
import '../../widgets/app_card.dart';
import '../session_voice_note.dart';
import '../voice_note_strings.dart';
import 'voice_note_player.dart';

/// The coach's voice report inside a session page: a player and the text under it.
/// [footer] lets the trainer app add its edit / record-again actions.
class CoachVoiceNoteCard extends StatelessWidget {
  final SessionVoiceNote note;
  final Future<List<int>> Function() loadAudio;
  final String? coachName;
  final Widget? footer;

  const CoachVoiceNoteCard({
    super.key,
    required this.note,
    required this.loadAudio,
    this.coachName,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final s = VoiceNoteStrings.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      key: const Key('coach_voice_note_card'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                child: Icon(Icons.graphic_eq, color: context.accentText, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(s.coachTitle(coachName), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          VoiceNotePlayer(note: note, loadAudio: loadAudio, strings: s),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: context.trackFill, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.textTitle, style: text.labelSmall?.copyWith(color: context.mutedText, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  note.hasText
                      ? note.transcript!.trim()
                      : note.status == VoiceTranscriptStatus.pending
                          ? s.textPending
                          : s.textMissing,
                  key: const Key('coach_voice_note_text'),
                  style: note.hasText
                      ? text.bodyMedium?.copyWith(height: 1.5)
                      : text.bodySmall?.copyWith(color: context.mutedText),
                ),
              ],
            ),
          ),
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ],
      ),
    );
  }
}
