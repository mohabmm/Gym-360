import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../providers/exercise_progress_providers.dart';

/// The coach's voice report for one session, or null when there is none (404).
final sessionVoiceNoteProvider = FutureProvider.autoDispose.family<SessionVoiceNote?, String>((ref, sessionId) {
  return SessionVoiceNoteApi(ref.watch(apiClientProvider)).get(SessionId(sessionId));
});

/// The voice report inside a session page: listen + read. Hidden while the pilot flag
/// (pt.voice_session_log) is off, while loading, on error, and when the coach recorded nothing.
class MemberVoiceNoteSection extends ConsumerWidget {
  final String sessionId;
  const MemberVoiceNoteSection({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptVoiceSessionLog);
    if ((mutOn(6269) ? (!on && sessionId.isEmpty) : ((mutOn(6270) ? (on) : (!on)) || (mutOn(6271) ? (sessionId.isNotEmpty) : (sessionId.isEmpty))))) return const SizedBox.shrink();
    final note = ref.watch(sessionVoiceNoteProvider(sessionId)).valueOrNull;
    if (note == null) return const SizedBox.shrink();
    final api = SessionVoiceNoteApi(ref.watch(apiClientProvider));
    return CoachVoiceNoteCard(
      note: note,
      coachName: ref.watch(myCoachNameProvider),
      loadAudio: () => api.audio(SessionId(sessionId)),
    );
  }
}
