import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/navy_card.dart';
import '../progress_journey.dart';
import '../progress_journey_strings.dart';
import '../progress_metric.dart';

/// The way since day one: what changed, then start, now and target with the road between them.
class JourneyHeroCard extends StatelessWidget {
  final ProgressJourney journey;
  final ProgressJourneyStrings strings;
  final DateTime now;
  final VoidCallback? onEditGoal;

  const JourneyHeroCard({
    super.key,
    required this.journey,
    required this.strings,
    required this.now,
    this.onEditGoal,
  });

  /// The target is in kilos: a weight kept in pounds, or no weight at all, has no road.
  WayToTarget? get _way {
    final change = journey.headline;
    final inKilos = change == null || (mutOn(2245) ? (change.unit != MetricValue.kg) : (change.unit == MetricValue.kg));
    return (mutOn(2246) ? (!(inKilos)) : (inKilos)) ? journey.wayToTarget : null;
  }

  @override
  Widget build(BuildContext context) {
    final way = _way;
    return NavyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ..._words(context),
        if (way != null) ...[const SizedBox(height: 12), _Road(share: way.share)],
        const SizedBox(height: 12),
        _Points(journey: journey, way: way, strings: strings, onEditGoal: onEditGoal),
      ]),
    );
  }

  List<Widget> _words(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final quiet = text.bodySmall?.copyWith(color: NavyCard.quiet);
    final change = journey.headline;
    final way = _way;
    return [
      Text(
        [
          strings.sinceDayOne(Duration(days: journey.daysSinceStart(now))),
          if (journey.goalType != null) strings.goal(journey.goalType),
        ].join(' · '),
        style: quiet,
      ),
      Text(change == null ? strings.baselineSet : strings.changeHeadline(change),
          style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.white)),
      if ((mutOn(2250) ? (!(way?.isDone ?? false)) : (way?.isDone ?? (mutOn(2251) ? (true) : (false)))))
        Text(strings.wayDone(way!), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: NavyCard.mint)),
      if (change == null) Text(strings.baselineSetHint, style: quiet),
      if ((mutOn(2253) ? (!(journey.baselineIsSelfReported)) : (journey.baselineIsSelfReported))) Text(strings.selfReportedBaseline, style: quiet),
    ];
  }
}

/// How much of the way is done, with a dot where the member stands.
class _Road extends StatelessWidget {
  final double share;

  const _Road({required this.share});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 16,
        child: Stack(alignment: Alignment.center, children: [
          NavyBar(share),
          Align(
            alignment: AlignmentDirectional(share * 2 - 1, 0),
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.white,
                border: Border.all(color: NavyCard.mint, width: 4),
              ),
            ),
          ),
        ]),
      );
}

/// Start, now and the target; without one, the way to set it.
class _Points extends StatelessWidget {
  final ProgressJourney journey;
  final WayToTarget? way;
  final ProgressJourneyStrings strings;
  final VoidCallback? onEditGoal;

  const _Points({required this.journey, required this.way, required this.strings, required this.onEditGoal});

  @override
  Widget build(BuildContext context) {
    final change = journey.headline;
    final way = this.way;
    final first = change?.firstValue ?? _firstReading();
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (first != null) Expanded(child: _point(context, strings.start, first)),
      // Green only for a step towards the goal, as in the rest of the page.
      if (change != null)
        Expanded(
          child: _point(context, strings.now, change.latestValue,
              color: (mutOn(2256) ? (change.tone != ChangeTone.good) : (change.tone == ChangeTone.good)) ? NavyCard.mint : AppColors.white),
        ),
      if ((mutOn(2257) ? (way != null && onEditGoal != null) : (way != null || onEditGoal != null))) Expanded(child: _goal(context, way)),
    ]);
  }

  /// Day one's own number while there is nothing to compare it with.
  MetricValue? _firstReading() {
    final start = journey.baseline!;
    for (final metric in ProgressMetric.values) {
      if (metric.valueOf(start) case final value?) return MetricValue(value, metric.unitFor(start));
    }
    return null;
  }

  Widget _point(BuildContext context, String label, MetricValue value, {Color color = AppColors.white}) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: text.bodySmall?.copyWith(color: NavyCard.quiet)),
      _number(context, value, color),
    ]);
  }

  /// Smaller where the screen is narrow or the text large, so three numbers never touch.
  Widget _number(BuildContext context, MetricValue value, Color color) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(strings.value(value),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: color)),
        ),
      );

  Widget _goal(BuildContext context, WayToTarget? way) {
    final text = Theme.of(context).textTheme;
    final edit = onEditGoal;
    final label = way == null ? (journey.goalType == null ? strings.setGoal : strings.editGoal) : strings.target;
    final content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisSize: (mutOn(2262) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
        Flexible(child: Text(label, style: text.bodySmall?.copyWith(color: way == null ? AppColors.white : NavyCard.quiet))),
        if (edit != null) ...[
          const SizedBox(width: 4),
          Icon(way == null ? Icons.flag_rounded : Icons.edit_rounded, size: 14, color: AppColors.white),
        ],
      ]),
      if (way != null) _number(context, way.target, AppColors.white),
    ]);
    if (edit == null) return content;
    return Semantics(
      button: true,
      hint: way == null ? null : strings.editGoal,
      child: InkWell(
        key: const Key('journey-edit-goal'),
        borderRadius: BorderRadius.circular(8),
        onTap: edit,
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 44), child: content),
      ),
    );
  }
}
