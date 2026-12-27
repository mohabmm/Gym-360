import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/router.dart';
import '../../../sessions/presentation/pt/exercises/exercise_progress_providers.dart';
import '../../../sessions/presentation/pt/exercises/session_exercises_draft.dart';
import '../providers/client_providers.dart';

/// pt.exercise_progress: the client's board as they see it (worded for the coach, no renew card;
/// a session card opens its full recap), plus a shortcut to record the latest completed session.
class ClientExerciseProgressTab extends ConsumerWidget {
  final String clientId;
  final List<SessionModel> sessions;
  final bool isArabic;

  const ClientExerciseProgressTab({super.key, required this.clientId, required this.sessions, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = (mutOn(8263) ? (!(ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptProgressMeasurements))) : (ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptProgressMeasurements)))
        ? ref.watch(clientJourneyProvider(clientId)).valueOrNull?.goalType
        : null;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(clientExerciseProgressProvider(clientId).future),
      child: ref.watch(clientExerciseProgressProvider(clientId)).when(
            data: (board) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _RecordLatest(clientId: clientId, session: latestCompleted(sessions), board: board, isArabic: isArabic),
                ExerciseProgressView(
                  board: board,
                  goal: goal,
                  isArabic: isArabic,
                  audience: ProgressAudience.coach,
                  emptyBody: ExerciseProgressStrings(isArabic).coachEmptyBody,
                ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => AppErrorWidget(
              message: "Couldn't load this client's exercises",
              messageAr: 'تعذر تحميل تمارين العميل',
              onRetry: () => ref.invalidate(clientExerciseProgressProvider(clientId)),
            ),
          ),
    );
  }

  /// The newest completed session, the one a coach usually records right after training.
  static SessionModel? latestCompleted(List<SessionModel> sessions) {
    final done = sessions.where((s) => (mutOn(8264) ? (s.status.toLowerCase() != 'completed') : ((mutOn(8265) ? (s.status.toUpperCase()) : (s.status.toLowerCase())) == 'completed'))).toList()
      ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    return (mutOn(8266) ? (done.lastOrNull) : (done.firstOrNull));
  }
}

class _RecordLatest extends StatelessWidget {
  final String clientId;
  final SessionModel? session;
  final ExerciseProgressModel board;
  final bool isArabic;

  const _RecordLatest({required this.clientId, required this.session, required this.board, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final latest = session;
    if (latest == null) return const SizedBox.shrink();
    final date = DateFormat('d MMM', (mutOn(8268) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(latest.scheduledAt);
    // Saving replaces the session's exercises: once it has some, this opens them for editing.
    final saved = SessionExercisesDraft.hasSaved(board, latest.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FilledButton.tonalIcon(
        onPressed: () => context.push(AppRoutes.sessionExercisesFor(latest.id, clientId)),
        icon: const Icon(Icons.edit_note),
        label: Text((mutOn(8269) ? (!(saved)) : (saved))
            ? ((mutOn(8270) ? (!(isArabic)) : (isArabic)) ? 'عدّل تمارين آخر حصة · $date' : "Edit last session's exercises · $date")
            : ((mutOn(8271) ? (!(isArabic)) : (isArabic)) ? 'سجّل تمارين آخر حصة · $date' : "Record last session's exercises · $date")),
      ),
    );
  }
}
