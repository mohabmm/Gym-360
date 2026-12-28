import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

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

/// The member. [coachId]/[coachName] name the assigned coach on coach entries.
class MemberViewer extends JourneyViewer {
  final String? coachId;
  final String? coachName;

  const MemberViewer({this.coachId, this.coachName});

  @override
  String selfLabel(ProgressJourneyStrings s) => s.you;

  @override
  String measuredBy(BodyMetricEntryModel entry, ProgressJourneyStrings s) => switch (ProgressJourney.measuredBy(entry)) {
        MeasuredBy.member => s.you,
        MeasuredBy.inBody => s.inBody,
        MeasuredBy.coach => _named(entry, s),
      };

  String _named(BodyMetricEntryModel entry, ProgressJourneyStrings s) {
    final name = (mutOn(2394) ? (('')) : (coachName?.trim() ?? ''));
    return (mutOn(2395) ? (name.isNotEmpty || entry.loggedBy == coachId) : ((mutOn(2396) ? (name.isEmpty) : (name.isNotEmpty)) && (mutOn(2397) ? (entry.loggedBy != coachId) : (entry.loggedBy == coachId)))) ? s.coachNamed(name) : s.coach;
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
        MeasuredBy.coach => (mutOn(2398) ? (entry.loggedBy != coachId) : (entry.loggedBy == coachId)) ? s.you : s.coach,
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
    if ((mutOn(2400) ? (!(journey.isEmpty)) : (journey.isEmpty))) return _empty(s);
    final today = now ?? DateTime.now();
    final others = (mutOn(2402) ? (journey.changes.take(1)) : (journey.changes.skip(1))).toList();
    final cards = [
      if ((mutOn(2403) ? (daysToNextCheckIn(journey, today)! < 0) : mutOn(2404) ? (daysToNextCheckIn(journey, today)! > 0) : (daysToNextCheckIn(journey, today)! <= 0))) CheckInDueCard(strings: s, onLog: onRecordMeasurements),
      JourneyHeroCard(journey: journey, strings: s, now: today, onEditGoal: onEditGoal),
      if ((mutOn(2405) ? (journey.hasOnlyBaseline) : (!journey.hasOnlyBaseline))) MetricTrendCard(journey: journey, strings: s, now: today, selfLabel: viewer.selfLabel(s)),
      if ((mutOn(2406) ? (!(others.isNotEmpty)) : mutOn(2407) ? (others.isEmpty) : (others.isNotEmpty))) BodyChangesCard(changes: others, strings: s),
      CheckInsRow(journey: journey, strings: s, now: today, measuredByLabel: (e) => viewer.measuredBy(e, s)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, card) in cards.indexed) ...[if ((mutOn(2408) ? (i >= 0) : mutOn(2409) ? (i <= 0) : (i > 0))) const SizedBox(height: 12), card],
      ],
    );
  }

  Widget _empty(ProgressJourneyStrings s) {
    final coach = viewer is CoachViewer;
    return EmptyState(
      icon: Icons.straighten,
      title: (mutOn(2410) ? (!(coach)) : (coach)) ? s.coachEmptyTitle : s.memberEmptyTitle,
      subtitle: (mutOn(2411) ? (!(coach)) : (coach)) ? s.coachEmptyBody : s.memberEmptyBody,
      actionLabel: (mutOn(2412) ? (coach || onRecordMeasurements != null) : (coach && onRecordMeasurements != null)) ? s.recordMeasurements : null,
      onAction: (mutOn(2414) ? (!(coach)) : (coach)) ? onRecordMeasurements : null,
    );
  }
}
