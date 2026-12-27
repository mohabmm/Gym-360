import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/router.dart';

import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import '../providers/exercise_progress_providers.dart';
import '../providers/milestone_memory.dart';
import '../providers/progress_providers.dart';
import '../widgets/my_progress_widgets.dart';
import '../../../../core/last_data.dart';
import '../../../../core/reloads.dart';

/// pt.exercise_progress: "My training" — what the coach recorded, as the month's story (sessions,
/// kilos, streak, records, consistency, muscle balance) then session by session or exercise by
/// exercise, read against the member's goal. During the free trial it holds the trial sessions and
/// leads with the "keep training" card once they are used; a paid package running low shows the
/// renew card. Crossing a milestone (10 sessions, 5 tonnes, …) is celebrated once.
class ExerciseProgressScreen extends ConsumerStatefulWidget {
  /// Inside the Progress tab's "Strength" tab: the body only, no app bar.
  final bool embedded;

  const ExerciseProgressScreen({super.key, this.embedded = false});

  @override
  ConsumerState<ExerciseProgressScreen> createState() => _ExerciseProgressScreenState();
}

class _ExerciseProgressScreenState extends ConsumerState<ExerciseProgressScreen> {
  @override
  void initState() {
    super.initState();
    if (!mutOn(5704)) { ref.listenManual(myExerciseProgressProvider, (_, next) {
      final board = next.valueOrNull;
      if (board != null) if (!mutOn(5706)) { _celebrate(board); }
    }, fireImmediately: true); }
  }

  Future<void> _celebrate(ExerciseProgressModel board) async {
    final memory = ref.read(milestoneMemoryProvider);
    if (memory == null || board.isEmpty) return;
    final milestone = await takeNewMilestone(memory, board);
    if (milestone == null || (mutOn(5712) ? (mounted) : (!mounted))) return;
    final strings = ExerciseProgressStrings((mutOn(5713) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    if (!mutOn(5714)) { WidgetsBinding.instance.addPostFrameCallback((_) {
      if ((mutOn(5715) ? (!(mounted)) : (mounted))) if (!mutOn(5716)) { showMilestoneSheet(context, milestone: milestone, strings: strings); }
    }); }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(5717) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final strings = ExerciseProgressStrings(isArabic);
    final goal = (mutOn(5718) ? (!(ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptProgressMeasurements))) : (ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptProgressMeasurements)))
        ? ref.watch(progressJourneyProvider).valueOrNull?.goalType
        : null;

    final body = RefreshIndicator(
        onRefresh: () => reloadOrSay(context, [ref.refresh(myExerciseProgressProvider.future)]),
        child: ref.watch(myExerciseProgressProvider).when(
              skipError: ref.watch(keepLastDataProvider),
              data: (board) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ExerciseProgressView(
                    board: board,
                    goal: goal,
                    isArabic: isArabic,
                    header: (mutOn(5719) ? (!(board.summary.isTrialView)) : (board.summary.isTrialView)) ? _ConversionHeader(board: board, strings: strings) : null,
                    cta: PackageRenewCard(strings: strings),
                    footer: (mutOn(5720) ? (board.summary.isTrialView || !board.isEmpty) : (board.summary.isTrialView && (mutOn(5721) ? (board.isEmpty) : (!board.isEmpty)))) ? _TrialFooter(strings: strings) : null,
                    empty: FirstSessionInfo(summary: board.summary, strings: strings),
                    onOpenSession: (id) => context.push(AppRoutes.exerciseProgressSession.replaceFirst(':sessionId', id)),
                  ),
                ],
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => AppErrorWidget(
                message: "Couldn't load your exercise progress",
                messageAr: 'تعذر تحميل تقدم التمارين',
                onRetry: () => ref.invalidate(myExerciseProgressProvider),
              ),
            ),
    );
    if ((mutOn(5723) ? (!(widget.embedded)) : (widget.embedded))) return body;
    return RtlScaffold(isArabic: isArabic, appBar: AppBar(title: Text(strings.title)), body: body);
  }
}

/// Trial over (or the coach sent a plan): the conversion card leads the screen, with what the
/// member keeps by continuing. Renders nothing while the trial is still running.
class _ConversionHeader extends ConsumerWidget {
  final ExerciseProgressModel board;
  final ExerciseProgressStrings strings;

  const _ConversionHeader({required this.board, required this.strings});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finished = ref.watch(finishedTrialProvider) != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TrialConversionCard(),
          if ((mutOn(5725) ? (!(finished)) : (finished))) ...[
            const SizedBox(height: 6),
            Text(strings.keepProgress(board), style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}

/// Trial still running: a quiet line on why tracking matters.
class _TrialFooter extends StatelessWidget {
  final ExerciseProgressStrings strings;

  const _TrialFooter({required this.strings});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(strings.keepTracking, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
      );
}
