import 'package:flutter/material.dart';

import '../../models/body_metric_model.dart';
import '../../widgets/empty_state.dart';
import '../progress_journey.dart';
import '../coach_journey_strings.dart';
import '../progress_journey_strings.dart';
import 'body_changes_card.dart';
import 'check_ins_cards.dart';
import 'journey_hero_card.dart';
import 'metric_trend_card.dart';

/// Who is looking: the member at their own progress, or a coach at a client's.
sealed class JourneyViewer {
  const JourneyViewer();

  String measuredBy(BodyMetricEntryModel entry, ProgressJourneyStrings s);

  /// Label for entries the member logged themself.
  String selfLabel(ProgressJourneyStrings s);
}

/// The member. [coachNames] names, by id, the coaches who took the measurements: each keeps their
/// own after the member moved to another.
class MemberViewer extends JourneyViewer {
  final Map<String, String> coachNames;

  const MemberViewer({this.coachNames = const {}});

  @override
  String selfLabel(ProgressJourneyStrings s) => s.you;

  @override
  String measuredBy(BodyMetricEntryModel entry, ProgressJourneyStrings s) => switch (ProgressJourney.measuredBy(entry)) {
        MeasuredBy.member => s.you,
        MeasuredBy.inBody => s.inBody,
        MeasuredBy.coach => _named(entry, s),
      };

  String _named(BodyMetricEntryModel entry, ProgressJourneyStrings s) {
    final name = coachNames[entry.loggedBy];
    return name == null ? s.coach : s.coachNamed(name);
  }
}

/// A coach viewing a client; entries they logged show as "You".
class CoachViewer extends JourneyViewer {
  final String coachId;

  const CoachViewer({required this.coachId});

  @override
  String selfLabel(ProgressJourneyStrings s) => s.client;

  @override
  String measuredBy(BodyMetricEntryModel entry, ProgressJourneyStrings s) => switch (ProgressJourney.measuredBy(entry)) {
        MeasuredBy.member => s.client,
        MeasuredBy.inBody => s.inBody,
        MeasuredBy.coach => entry.loggedBy == coachId ? s.you : s.coach,
      };
}

/// pt.progress_measurements: progress from day one. The way to the target, one chart, the rest of
/// the body, and the check-ins (each opens its report). A due check-in comes first.
/// Not scrollable itself; put it in a ListView / SliverToBoxAdapter.
class ProgressJourneyView extends StatelessWidget {
  final ProgressJourney journey;
  final bool isArabic;
  final JourneyViewer viewer;
  final VoidCallback? onEditGoal;

  /// Opens the measurements form; null when this viewer may not log now.
  final VoidCallback? onRecordMeasurements;
  final DateTime? now;

  const ProgressJourneyView({
    super.key,
    required this.journey,
    required this.isArabic,
    required this.viewer,
    this.onEditGoal,
    this.onRecordMeasurements,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final s = viewer is CoachViewer ? CoachJourneyStrings(isArabic) : ProgressJourneyStrings(isArabic);
    if (journey.isEmpty) return _empty(s);
    final today = now ?? DateTime.now();
    final others = journey.changes.skip(1).toList();
    final cards = [
      if (daysToNextCheckIn(journey, today)! <= 0) CheckInDueCard(strings: s, onLog: onRecordMeasurements),
      JourneyHeroCard(journey: journey, strings: s, now: today, onEditGoal: onEditGoal),
      if (!journey.hasOnlyBaseline) MetricTrendCard(journey: journey, strings: s, now: today, selfLabel: viewer.selfLabel(s)),
      if (others.isNotEmpty) BodyChangesCard(changes: others, strings: s),
      CheckInsRow(journey: journey, strings: s, now: today, measuredByLabel: (e) => viewer.measuredBy(e, s)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, card) in cards.indexed) ...[if (i > 0) const SizedBox(height: 12), card],
      ],
    );
  }

  Widget _empty(ProgressJourneyStrings s) {
    final coach = viewer is CoachViewer;
    return EmptyState(
      icon: Icons.straighten,
      title: coach ? s.coachEmptyTitle : s.memberEmptyTitle,
      subtitle: coach ? s.coachEmptyBody : s.memberEmptyBody,
      actionLabel: coach && onRecordMeasurements != null ? s.recordMeasurements : null,
      onAction: coach ? onRecordMeasurements : null,
    );
  }
}
