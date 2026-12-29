import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/router.dart';
import '../../../progress/presentation/providers/exercise_progress_providers.dart';
import 'journey_cards.dart' show journeySnapshotProvider;
import 'journey_strings.dart';

bool _isArabic(BuildContext context) => Localizations.localeOf(context).languageCode == 'ar';

/// Home: the latest coached session as a story, with what went up, what the coach said and what
/// comes next. Opens the full recap. Renders nothing until the coach logs a session.
class LatestSessionCard extends ConsumerWidget {
  const LatestSessionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = _isArabic(context);
    final journey = ref.watch(journeySnapshotProvider(isArabic));
    if (journey == null) return const SizedBox.shrink();
    return switch ((journey.latestSession, journey.latestHighlights)) {
      (final session?, final highlights?) => AppCard(
          key: const Key('latest_session_card'),
          padding: const EdgeInsets.all(16),
          onTap: () => context.push(AppRoutes.exerciseProgressSession.replaceFirst(':sessionId', session.sessionId)),
          child: _Story(
            session: session,
            highlights: highlights,
            when: JourneyStrings(isArabic).latestSession(journey),
            coach: ref.watch(coachOfSessionProvider(session.sessionId)),
          ),
        ),
      _ => const SizedBox.shrink(),
    };
  }
}

class _Story extends StatelessWidget {
  final SessionSummaryModel session;
  final SessionHighlights highlights;
  final String when;
  final String? coach;

  const _Story({required this.session, required this.highlights, required this.when, required this.coach});

  @override
  Widget build(BuildContext context) {
    final s = JourneyStrings(_isArabic(context));
    final text = Theme.of(context).textTheme;
    final recap = session.coachRecap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Head(when: when, title: s.sessionTitle(session)),
        _Wins(highlights),
        if (recap?.feedback case final feedback?) ...[
          const SizedBox(height: 12),
          _CoachSaid(coach: s.coachSaid(coach), words: feedback),
        ],
        if (recap != null && recap.hasFocus) ...[const SizedBox(height: 10), _NextFocus(s.nextFocus(recap))],
        const SizedBox(height: 10),
        Text(s.seeRecap, style: text.labelLarge?.copyWith(color: context.accentText, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _Head extends StatelessWidget {
  final String when;
  final String title;

  const _Head({required this.when, required this.title});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
          child: Icon(Icons.bolt_rounded, color: accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(when, style: text.labelMedium?.copyWith(color: context.mutedText)),
              Text(title,
                  key: const Key('latest_session_title'), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        const Icon(Icons.chevron_right, color: AppColors.grey400),
      ],
    );
  }
}

/// Records, or else what went up, and the heaviest set; nothing for a session without any.
class _Wins extends StatelessWidget {
  final SessionHighlights highlights;

  const _Wins(this.highlights);

  @override
  Widget build(BuildContext context) {
    final s = JourneyStrings(_isArabic(context));
    final recap = highlights.recap;
    final pills = [
      if (recap.personalBests > 0)
        _Pill(icon: Icons.emoji_events_rounded, text: s.records(recap), color: AppColors.accentGold)
      else if (recap.improved > 0)
        _Pill(icon: TrendIcons.upRounded, text: s.improved(recap), color: AppColors.success),
      if (s.topSet(highlights) case final top?) _Pill(icon: Icons.fitness_center_rounded, text: top, color: context.chipText),
    ];
    if (pills.isEmpty) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(top: 12), child: Wrap(spacing: 8, runSpacing: 8, children: pills));
  }
}

class _NextFocus extends StatelessWidget {
  final String text;

  const _NextFocus(this.text);

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.flag_rounded, size: 18, color: context.accentText),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: context.accentText, fontWeight: FontWeight.w600)),
          ),
        ],
      );
}

/// What the coach wrote after the session, in their own words.
class _CoachSaid extends StatelessWidget {
  final String coach;
  final String words;

  const _CoachSaid({required this.coach, required this.words});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: context.softFill, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(coach, style: text.labelSmall?.copyWith(color: context.mutedText, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('«$words»',
              key: const Key('latest_session_feedback'),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(height: 1.4)),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _Pill({required this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
}

/// Home: how close the next round number of coached sessions is ("1 session to go to 5").
/// Opens "My training". Renders nothing before the first session or past the last milestone.
class NextMilestoneCard extends ConsumerWidget {
  const NextMilestoneCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = _isArabic(context);
    final milestone = ref.watch(journeySnapshotProvider(isArabic))?.nextMilestone;
    if (milestone == null) return const SizedBox.shrink();
    final s = JourneyStrings(isArabic);
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    return AppCard(
      key: const Key('next_milestone_card'),
      padding: const EdgeInsets.all(16),
      onTap: () => context.push(AppRoutes.exerciseProgress),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: AppColors.accentGold.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.flag_circle_rounded, color: AppColors.accentGold),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(s.nextMilestone(milestone), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                    Text(s.milestoneLeft(milestone),
                        key: const Key('next_milestone_left'),
                        style: text.labelMedium?.copyWith(color: context.accentText, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: milestone.progress,
                    minHeight: 8,
                    backgroundColor: context.trackFill,
                    valueColor: AlwaysStoppedAnimation(accent),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
