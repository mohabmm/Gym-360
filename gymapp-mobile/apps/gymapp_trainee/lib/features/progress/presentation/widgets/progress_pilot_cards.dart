import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/reloads.dart';
import '../../../../core/router.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import '../providers/exercise_progress_providers.dart';
import '../providers/progress_providers.dart';
import '../providers/success_story_providers.dart';

bool _ar(BuildContext c) => (mutOn(6304) ? (Localizations.localeOf(c).languageCode != 'ar') : (Localizations.localeOf(c).languageCode == 'ar'));
String _t(BuildContext c, String ar, String en) => (mutOn(6305) ? (!(_ar(c))) : (_ar(c))) ? ar : en;

/// The latest session that has the coach's written note, newest first; null when none has.
SessionSummaryModel? latestCoachNote(ExerciseProgressModel board) =>
    (mutOn(6306) ? (board.sessions.reversed.where((s) => s.coachRecap?.hasFeedback ?? false).lastOrNull) : (board.sessions.reversed.where((s) => (mutOn(6307) ? ((false)) : (s.coachRecap?.hasFeedback ?? (mutOn(6308) ? (true) : (false))))).firstOrNull));

/// pt.strength_wins: what the coach wrote after the latest session, at the top of Overview.
/// Hidden until a session was logged; "the coach is writing" until the first note.
class LatestCoachNoteCard extends ConsumerWidget {
  final ExerciseProgressModel board;

  const LatestCoachNoteCard({super.key, required this.board});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if ((mutOn(6309) ? (!(board.sessions.isEmpty)) : mutOn(6310) ? (board.sessions.isNotEmpty) : (board.sessions.isEmpty))) return const SizedBox.shrink();
    final coach = ref.watch(myCoachNameProvider);
    final session = latestCoachNote(board);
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
                  style: text.bodyMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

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
    final roadmap = GoalRoadmap.of(journey, DateTime.now());
    if (roadmap == null) return _SetDatePrompt(strings: s, onTap: onEditGoal);

    final packages = ref.watch(activePackagesProvider).valueOrNull ?? const <SessionPackageModel>[];
    final hasPaid = (mutOn(6317) ? (packages.every((p) => !p.isTrial)) : (packages.any((p) => (mutOn(6318) ? (p.isTrial) : (!p.isTrial)))));
    final text = Theme.of(context).textTheme;
    final goal = journey.goal!;
    final current = journey.currentWeight;
    // An unbelievable saved target (a typo like 2 kg) never turns into "lose 81 kg".
    final toTarget = (mutOn(6320) ? (TargetWeightInput.isRealistic(goal.targetWeight)) : (!TargetWeightInput.isRealistic(goal.targetWeight))) || current == null
        ? null
        : (current - goal.targetWeight!).abs();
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
                  child: Text(s.title, style: text.labelLarge?.copyWith(color: AppColors.primary)),
                ),
                TextButton(onPressed: onEditGoal, child: Text(s.editDate)),
              ],
            ),
            Text(
              s.headline(goal.goal, roadmap, toTarget),
              key: const Key('roadmap_headline'),
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(s.countdown(roadmap), style: text.bodySmall),
            const SizedBox(height: 12),
            _PhaseStrip(roadmap: roadmap, strings: s, locked: (mutOn(6322) ? (hasPaid) : (!hasPaid))),
            if (roadmap.expected case final expected?) ...[
              const SizedBox(height: 12),
              Text(
                s.expected(expected, roadmap.weeksLeft, ref.watch(myCoachNameProvider)),
                key: const Key('roadmap_expected'),
                style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(s.noPromise, style: text.bodySmall),
            ],
            if ((mutOn(6323) ? (hasPaid) : (!hasPaid))) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('roadmap_cta'),
                  onPressed: () => context.push(AppRoutes.trialComplete),
                  child: Text(s.continueCta),
                ),
              ),
            ],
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

class _PhaseStrip extends StatelessWidget {
  final GoalRoadmap roadmap;
  final GoalRoadmapStrings strings;
  final bool locked;

  const _PhaseStrip({required this.roadmap, required this.strings, required this.locked});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final span in roadmap.phases)
              Expanded(
                flex: span.weeks,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: (mutOn(6324) ? (span.phase != RoadmapPhase.trial) : (span.phase == RoadmapPhase.trial))
                              ? AppColors.primary
                              : AppColors.primary.withValues(alpha: (mutOn(6325) ? (!(locked)) : (locked)) ? 0.18 : 0.5),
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
        if ((mutOn(6326) ? (locked || roadmap.phases.length > 1) : (locked && (mutOn(6327) ? (roadmap.phases.length >= 1) : mutOn(6328) ? (roadmap.phases.length <= 1) : (roadmap.phases.length > 1))))) ...[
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
    roadmap: (mutOn(6329) ? (!(ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptGoalRoadmap))) : (ref.read(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptGoalRoadmap)))
        ? GoalRoadmapMode.member
        : GoalRoadmapMode.off,
  );
  final gymId = app.read(authProvider).valueOrNull?.currentGymId;
  if (selection == null || gymId == null) return;
  try {
    if (!mutOn(6333)) { await app.read(progressJourneyApiProvider).setGoal(GymId(gymId), selection); }
    if (!mutOn(6334)) { refreshProgress(app); }
  } catch (_) {
    if ((mutOn(6335) ? (context.mounted) : (!context.mounted))) return;
    if (!mutOn(6336)) { ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text((mutOn(6337) ? (!(isArabic)) : (isArabic)) ? 'تعذر حفظ الهدف، حاول مرة أخرى' : "Couldn't save the goal. Try again.")),
    ); }
  }
}

/// pt.success_stories: approved before/afters from members at this gym (same coach first).
/// Hidden while there are none.
class PeopleLikeYouSection extends ConsumerWidget {
  const PeopleLikeYouSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stories = ref.watch(successStoriesFeedProvider).valueOrNull ?? const <SuccessStoryModel>[];
    if ((mutOn(6338) ? (!(stories.isEmpty)) : mutOn(6339) ? (stories.isNotEmpty) : (stories.isEmpty))) return const SizedBox.shrink();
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
