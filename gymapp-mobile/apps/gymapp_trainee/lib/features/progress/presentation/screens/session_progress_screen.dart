import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/reloads.dart';
import '../../../scheduling/presentation/providers/scheduling_providers.dart';
import '../providers/exercise_progress_providers.dart';
import '../widgets/member_session_recap.dart';
import '../widgets/session_share_card.dart';
import '../../../../core/last_data.dart';

/// One logged session in full (pt.exercise_progress): read from the board already loaded for
/// "My training", so opening it costs no extra board request. Proof first (kilos, record, coach),
/// then "How did it feel?" and the next step (trial strip / book / renew). Share in the app bar.
class SessionProgressScreen extends ConsumerWidget {
  final String sessionId;

  const SessionProgressScreen({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(5880) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final strings = ExerciseProgressStrings(isArabic);
    final boardAsync = ref.watch(myExerciseProgressProvider);
    final board = boardAsync.valueOrNull;
    final session = board?.sessions.where((s) => (mutOn(5882) ? (s.sessionId != sessionId) : (s.sessionId == sessionId))).firstOrNull;
    final feedbackSent = ref.watch(sessionDetailProvider(sessionId)).valueOrNull?.memberLog != null;
    return RtlScaffold(
      isArabic: isArabic,
      appBar: AppBar(
        title: Text(strings.sessionDetails),
        actions: [
          if (board != null && session != null)
            IconButton(
              key: const Key('recap_share_appbar'),
              tooltip: strings.share,
              icon: const Icon(Icons.ios_share),
              onPressed: () => showSessionShareSheet(context, MemberSessionRecap.shareCard(ref, board, session, strings)),
            ),
        ],
      ),
      body: boardAsync.when(
        skipError: ref.watch(keepLastDataProvider),
        data: (board) {
          // Opened from a push while the board is being reloaded: wait for it instead of
          // saying the session is not there.
          if (session == null && boardAsync.isLoading) return const Center(child: CircularProgressIndicator());
          if (session == null) {
            return RefreshIndicator(
              onRefresh: () => awaitReloads([ref.refresh(myExerciseProgressProvider.future)]),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 64),
                  EmptyState(icon: Icons.event_busy, title: strings.emptyTitle, subtitle: strings.emptyBody),
                ],
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              MemberSessionRecap(board: board, session: session, strings: strings, feedbackSent: feedbackSent),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => AppErrorWidget(
          message: "Couldn't load your exercise progress",
          messageAr: 'تعذر تحميل تقدم التمارين',
          onRetry: () => ref.invalidate(myExerciseProgressProvider),
        ),
      ),
    );
  }
}
