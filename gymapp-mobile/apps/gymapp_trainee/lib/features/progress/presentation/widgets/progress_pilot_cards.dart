import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/reloads.dart';
import '../../../../core/router.dart';
import '../../../home/domain/journey_snapshot.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../providers/exercise_progress_providers.dart';
import '../providers/progress_providers.dart';
import '../providers/success_story_providers.dart';

bool _ar(BuildContext c) => Localizations.localeOf(c).languageCode == 'ar';
String _t(BuildContext c, String ar, String en) => _ar(c) ? ar : en;

/// The latest session that has the coach's written note, newest first; null when none has.
SessionSummaryModel? latestCoachNote(ExerciseProgressModel board) =>
    board.sessions.reversed.where((s) => s.coachRecap?.hasFeedback ?? false).firstOrNull;

/// pt.strength_wins: what the coach wrote after the latest session, at the top of Overview.
/// Hidden until a session was logged; "the coach is writing" until the first note.
class LatestCoachNoteCard extends ConsumerWidget {
  final ExerciseProgressModel board;

  const LatestCoachNoteCard({super.key, required this.board});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (board.sessions.isEmpty) return const SizedBox.shrink();
    final session = latestCoachNote(board);
    final coach = ref.watch(coachOfSessionProvider((session ?? board.sessions.last).sessionId));
    final recap = session?.coachRecap;
    final text = Theme.of(context).textTheme;
    final who = coach == null ? _t(context, 'الكابتن', 'Your coach') : _t(context, 'كابتن $coach', 'Coach $coach');
    return Card(
      key: const Key('coach_note_card'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                  child: const Icon(Icons.sports, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(who, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      Text(
                        session == null
                            ? _t(context, 'بعد الحصة', 'After your session')
                            : _t(context, 'بعد حصة ${session.sessionNumber}', 'After session ${session.sessionNumber}'),
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (recap == null)
              Text(
                _t(
                  context,
                  'الكابتن بيكتب ملخص الحصة… هيظهر هنا.',
                  'Your coach is writing the session recap… it shows up here.',
                ),
                style: text.bodyMedium,
              )
            else ...[
              Text('«${recap.feedback}»', key: const Key('coach_note_text'), style: text.bodyLarge),
              if (recap.nextSessionFocus != null) ...[
                const SizedBox(height: 8),
                Text(
                  _t(context, 'الحصة الجاية: ${recap.nextSessionFocus}', 'Next session: ${recap.nextSessionFocus}'),
                  style: text.bodyMedium?.copyWith(color: context.accentText, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

bool _neverBought(WidgetRef ref) =>
    !PackageBalance.of(ref.watch(allPackagesProvider).valueOrNull ?? const []).trialStageOver;

/// pt.goal_roadmap: the member's goal and date as a week-by-week plan with what to expect.
/// No date yet → a prompt to set one. The weeks after the trial look locked until they have a
/// paid package; the button opens the gym's packages and prices.
class GoalRoadmapCard extends ConsumerWidget {
  final VoidCallback onEditGoal;

  const GoalRoadmapCard({super.key, required this.onEditGoal});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journey = ref.watch(progressJourneyProvider).valueOrNull;
    if (journey == null) return const SizedBox.shrink();
    final s = GoalRoadmapStrings(_ar(context));
    // Packages that did not load say nothing: a member who paid must not be sold one again.
    final packages = ref.watch(activePackagesProvider).valueOrNull;
    final hasPaid = packages == null || packages.any((p) => !p.isTrial);
    final roadmap = GoalRoadmap.of(journey, DateTime.now(), trial: !hasPaid && _neverBought(ref));
    if (roadmap == null) return _SetDatePrompt(strings: s, onTap: onEditGoal);

    final text = Theme.of(context).textTheme;
    final goal = journey.goal!;
    // An unbelievable saved target (a typo like 2 kg) never turns into "lose 81 kg".
    final toTarget = GoalRoadmap.distanceToTarget(goal, journey.currentWeight);
    final estimator = ref.watch(coachNamesProvider)[goal.expectedSetBy];
    return Card(
      key: const Key('goal_roadmap_card'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(s.title, style: text.labelLarge?.copyWith(color: context.accentText)),
                ),
                TextButton(onPressed: onEditGoal, child: Text(s.editDate)),
              ],
            ),
            Text(
              s.headline(goal.goal, roadmap, toTarget),
              key: const Key('roadmap_headline'),
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (s.restOfTheWay(roadmap, targetKg: goal.realTarget, kgToTarget: toTarget) case final rest?)
              Text(rest, key: const Key('roadmap_rest'), style: text.bodyMedium),
            const SizedBox(height: 2),
            Text(s.countdown(roadmap), style: text.bodySmall),
            _PhaseStrip(roadmap: roadmap, strings: s, locked: !hasPaid),
            if (roadmap.expected case final expected?) ...[
              const SizedBox(height: 12),
              Text(
                s.expected(expected, roadmap.weeksLeft, estimator),
                key: const Key('roadmap_expected'),
                style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(s.noPromise, style: text.bodySmall),
            ],
            if (roadmap.beforeTheChange case final old?) ...[
              const SizedBox(height: 8),
              Text(s.beforeTheChange(old, estimator), key: const Key('roadmap_before_change'), style: text.bodySmall),
            ],
            if (!hasPaid && !roadmap.isToday) _GoOnButton(strings: s),
          ],
        ),
      ),
    );
  }
}

class _SetDatePrompt extends StatelessWidget {
  final GoalRoadmapStrings strings;
  final VoidCallback onTap;

  const _SetDatePrompt({required this.strings, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      key: const Key('goal_roadmap_prompt'),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: const Icon(Icons.event_available, color: AppColors.primary, size: 32),
        title: Text(strings.setDateTitle, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text(strings.setDateBody),
        trailing: FilledButton.tonal(onPressed: onTap, child: Text(strings.setDate)),
      ),
    );
  }
}

/// To the page after the trial, where the member picks a package.
class _GoOnButton extends StatelessWidget {
  final GoalRoadmapStrings strings;

  const _GoOnButton({required this.strings});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('roadmap_cta'),
            onPressed: () => context.push(AppRoutes.trialComplete),
            child: Text(strings.continueCta),
          ),
        ),
      );
}

class _PhaseStrip extends StatelessWidget {
  final GoalRoadmap roadmap;
  final GoalRoadmapStrings strings;
  final bool locked;

  const _PhaseStrip({required this.roadmap, required this.strings, required this.locked});

  /// By its weeks, but never under a fifth of the strip: a one-week phase cut its own name off.
  int _widthOf(RoadmapPhaseSpan span) {
    final total = roadmap.phases.fold(0, (sum, p) => sum + p.weeks);
    return max(span.weeks * 5, total);
  }

  @override
  Widget build(BuildContext context) {
    if (roadmap.phases.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            for (final span in roadmap.phases)
              Expanded(
                flex: _widthOf(span),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: span.startWeek == 1
                              ? AppColors.primary
                              : AppColors.primary.withValues(alpha: locked ? 0.18 : 0.5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.phase(span.phase),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall,
                      ),
                      Text(strings.weekRange(span), maxLines: 1, style: text.labelSmall?.copyWith(color: Colors.grey)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (locked && roadmap.phases.length > 1) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.lock_outline, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Expanded(child: Text(strings.lockedHint, style: text.bodySmall?.copyWith(color: Colors.grey))),
            ],
          ),
        ],
      ],
    );
  }
}

/// Opens the goal picker (with the date fields when pt.goal_roadmap is on) and saves the pick.
Future<void> editMyGoal(BuildContext context, WidgetRef ref, ProgressJourney journey) async {
  final isArabic = _ar(context);
  final app = appOf(context);
  final selection = await showGoalPicker(
    context,
    strings: ProgressJourneyStrings(isArabic),
    current: journey.goal,
    roadmap: ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptGoalRoadmap)
        ? GoalRoadmapMode.member
        : GoalRoadmapMode.off,
    currentWeight: journey.currentWeight,
  );
  final gymId = app.read(authProvider).valueOrNull?.currentGymId;
  if (selection == null || gymId == null) return;
  try {
    await app.read(progressJourneyApiProvider).setGoal(GymId(gymId), selection);
    refreshProgress(app);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(isArabic ? 'تعذر حفظ الهدف، حاول مرة أخرى' : "Couldn't save the goal. Try again.")),
    );
  }
}

/// pt.success_stories: approved before/afters from members at this gym (same coach first).
/// Hidden while there are none.
class PeopleLikeYouSection extends ConsumerWidget {
  const PeopleLikeYouSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stories = ref.watch(successStoriesFeedProvider).valueOrNull ?? const <SuccessStoryModel>[];
    if (stories.isEmpty) return const SizedBox.shrink();
    final s = SuccessStoryStrings(_ar(context));
    final client = ref.read(apiClientProvider);
    return Column(
      key: const Key('people_like_you'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.peopleLikeYou, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        SizedBox(
          height: 290,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: stories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => SizedBox(
              width: 260,
              child: BeforeAfterTile(story: stories[i], client: client, strings: s),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
