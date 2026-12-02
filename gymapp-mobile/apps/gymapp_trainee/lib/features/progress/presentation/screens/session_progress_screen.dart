import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/router.dart';
import '../providers/exercise_progress_providers.dart';
import '../widgets/my_progress_widgets.dart';

/// One logged session in full (pt.exercise_progress): read from the board already loaded for
/// "My training", so opening it costs no request. Ends with the next step: book the next session
/// (gyms with self-booking) and, when the package is nearly used, renew.
class SessionProgressScreen extends ConsumerWidget {
  final String sessionId;

  const SessionProgressScreen({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final strings = ExerciseProgressStrings(isArabic);
    final canBook = ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.schedulingBooking);
    return RtlScaffold(
      isArabic: isArabic,
      appBar: AppBar(title: Text(strings.sessionDetails)),
      body: ref.watch(myExerciseProgressProvider).when(
            data: (board) {
              final session = board.sessions.where((s) => s.sessionId == sessionId).firstOrNull;
              if (session == null) {
                return EmptyState(icon: Icons.event_busy, title: strings.emptyTitle, subtitle: strings.emptyBody);
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SessionRecapView(
                    board: board,
                    session: session,
                    strings: strings,
                    actions: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (canBook) ...[
                          FilledButton.icon(
                            onPressed: () => context.push(AppRoutes.bookSession),
                            icon: const Icon(Icons.event_available),
                            label: Text(strings.bookNextSession),
                          ),
                          const SizedBox(height: 12),
                        ],
                        PackageRenewCard(strings: strings),
                      ],
                    ),
                  ),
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
