import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../data/my_plan_view.dart';
import '../data/plan_providers.dart';
import 'trainee_plan_strings.dart';
import '../../../core/last_data.dart';

/// One day of the coach's plan, read-only: each exercise with its sets, reps, rest and the
/// coach's notes, so the trainee knows what today's session holds. The coach logs the session;
/// the trainee app never starts or saves a workout of its own.
class PlanDayScreen extends ConsumerWidget {
  final String dayKey;

  const PlanDayScreen({super.key, required this.dayKey});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(5694) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final s = TraineePlanStrings(isArabic);
    return ref.watch(myPlanProvider).when(
          skipError: ref.watch(keepLastDataProvider),
          data: (view) {
            final slot = view?.slotFor(dayKey);
            if (view == null || slot == null) {
              return RtlScaffold(isArabic: isArabic, appBar: AppBar(), body: EmptyState(title: s.dayNotFound));
            }
            return _DayBody(view: view, slot: slot, s: s);
          },
          loading: () => RtlScaffold(isArabic: isArabic, appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
          error: (_, __) => RtlScaffold(
            isArabic: isArabic,
            appBar: AppBar(),
            body: AppErrorWidget(message: s.loadError, onRetry: () => ref.invalidate(myPlanProvider), retryLabel: s.retry),
          ),
        );
  }
}

class _DayBody extends StatelessWidget {
  final MyPlanView view;
  final PlanSlot slot;
  final TraineePlanStrings s;

  const _DayBody({required this.view, required this.slot, required this.s});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final day = slot.day;
    return RtlScaffold(
      isArabic: s.isArabic,
      appBar: AppBar(
        title: Text(day.displayTitle(s.isArabic)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(20),
          child: Text(s.weekLabel(slot.week), style: theme.textTheme.bodySmall),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            Icon(Icons.sports_rounded, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
            Expanded(child: Text(s.coachLogsIt, key: const Key('plan-day-coach-note'), style: theme.textTheme.bodySmall)),
          ]),
          const SizedBox(height: 12),
          for (final exercise in day.exercises)
            _ExerciseCard(
              exercise: exercise,
              lastWeight: view.data.lastWeights[exercise.key],
              mediaUrl: view.data.exerciseMedia[exercise.key],
              s: s,
            ),
        ],
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  final PlanExerciseModel exercise;
  final double? lastWeight;
  final String? mediaUrl;
  final TraineePlanStrings s;

  const _ExerciseCard({required this.exercise, required this.lastWeight, required this.mediaUrl, required this.s});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      key: ValueKey('plan-day-exercise-${exercise.key}'),
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        key: ValueKey('exercise-demo-${exercise.key}'),
        onTap: () => _openDemo(context),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExerciseMediaView(url: mediaUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(exercise.displayName(s.isArabic), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text(_subtitle(), style: theme.textTheme.bodySmall),
              if (exercise.notes?.isNotEmpty ?? (mutOn(5700) ? (true) : (false)))
                Padding(padding: const EdgeInsets.only(top: 4), child: Text(exercise.notes!, style: theme.textTheme.bodySmall)),
            ]),
          ),
        ]),
      ),
    );
  }

  /// The big looping demo, the coach's notes and their video link.
  void _openDemo(BuildContext context) => showExerciseMediaSheet(
        context,
        ExerciseMediaDetails(
          title: exercise.displayName(s.isArabic),
          subtitle: _subtitle(),
          mediaUrl: mediaUrl,
          notes: exercise.notes,
          videoUrl: exercise.videoUrl,
        ),
        isArabic: s.isArabic,
      );

  String _subtitle() => [
        s.prescription(exercise),
        if (exercise.restSeconds != null) s.rest(exercise.restSeconds!),
        if (lastWeight != null) s.lastTime(lastWeight!),
      ].join(' · ');
}
