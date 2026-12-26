import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/router.dart';

import '../providers/exercise_progress_providers.dart';
import 'member_voice_note_section.dart';
import 'session_recap_actions.dart';
import 'session_share_card.dart';

/// A logged session as the member sees it: the shared recap (coach named, record shareable),
/// then "How did it feel?" and the next step (trial strip / renew).
class MemberSessionRecap extends ConsumerWidget {
  final ExerciseProgressModel board;
  final SessionSummaryModel session;
  final ExerciseProgressStrings strings;

  /// Whether the member already sent feedback for this session (hides the feel row's buttons).
  final bool feedbackSent;

  const MemberSessionRecap({
    super.key,
    required this.board,
    required this.session,
    required this.strings,
    this.feedbackSent = false,
  });

  /// The share card for [session], with the gym's name (fallback "My gym").
  static SessionShareCard shareCard(WidgetRef ref, ExerciseProgressModel board, SessionSummaryModel session,
      ExerciseProgressStrings strings) {
    return SessionShareCard(
      board: board,
      session: session,
      strings: strings,
      gymName: ref.read(shareGymNameProvider) ?? ((mutOn(6243) ? (!(strings.isArabic)) : (strings.isArabic)) ? 'الجيم' : 'My gym'),
      coachName: ref.read(myCoachNameProvider),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SessionRecapView(
      board: board,
      session: session,
      strings: strings,
      coachName: ref.watch(myCoachNameProvider),
      forMember: true,
      coachVoiceNote: MemberVoiceNoteSection(sessionId: session.sessionId),
      onShare: () => showSessionShareSheet(context, shareCard(ref, board, session, strings)),
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SessionFeelRow(sessionId: session.sessionId, alreadySent: feedbackSent),
          TrialProgressStrip(summary: board.summary, strings: strings),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('recap_see_my_progress'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => context.go(AppRoutes.progress),
            icon: const Icon(Icons.trending_up),
            label: Text(strings.seeMyProgress),
          ),
        ],
      ),
    );
  }
}
