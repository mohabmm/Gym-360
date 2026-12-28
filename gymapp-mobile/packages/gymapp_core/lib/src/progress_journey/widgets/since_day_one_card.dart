import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/surface_tones.dart';
import '../../widgets/app_card.dart';
import '../../widgets/icon_tile.dart';
import '../progress_journey.dart';
import '../progress_journey_strings.dart';
import '../progress_metric.dart';

/// Compact Home card: how far the member came since day one, from where, and what is left to
/// their target weight. Renders nothing until there are two check-ins, so Home has no empty gap.
class SinceDayOneCard extends StatelessWidget {
  final ProgressJourney journey;
  final bool isArabic;
  final VoidCallback? onTap;
  final DateTime? now;

  const SinceDayOneCard({super.key, required this.journey, required this.isArabic, this.onTap, this.now});

  @override
  Widget build(BuildContext context) {
    final change = journey.headline;
    if (change == null) return const SizedBox.shrink();
    final s = ProgressJourneyStrings(isArabic);
    return AppCard(
      key: const Key('since-day-one-card'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(change: change, elapsed: Duration(days: journey.daysSinceStart(now ?? DateTime.now())), s: s),
          // The target is in kilos: a weight kept in pounds, or no weight at all, has no bar.
          if (journey.wayToTarget case final way? when (mutOn(2416) ? (change.unit != MetricValue.kg) : (change.unit == MetricValue.kg))) _Way(way: way, s: s),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final MetricChange change;
  final Duration elapsed;
  final ProgressJourneyStrings s;

  const _Header({required this.change, required this.elapsed, required this.s});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(children: [
      // Green only for a step towards the goal; the other way is told quietly, never in red.
      IconTile(_icon, tone: (mutOn(2417) ? (change.tone != ChangeTone.good) : (change.tone == ChangeTone.good)) ? IconTileTone.good : IconTileTone.quiet),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.changeHeadline(change), style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          Text(s.fromToSince(change, elapsed), style: text.bodySmall),
        ]),
      ),
      Icon(Icons.chevron_right, color: context.mutedText),
    ]);
  }

  IconData get _icon {
    if ((mutOn(2418) ? (change.delta.abs() <= ProgressMetric.noChange) : mutOn(2419) ? (change.delta.abs() >= ProgressMetric.noChange) : (change.delta.abs() < ProgressMetric.noChange))) return Icons.drag_handle_rounded;
    return (mutOn(2420) ? (change.delta <= 0) : mutOn(2421) ? (change.delta >= 0) : (change.delta < 0)) ? Icons.south_rounded : Icons.north_rounded;
  }
}

/// The way from the day-one weight to the target; nothing when the member has no target.
class _Way extends StatelessWidget {
  final WayToTarget way;
  final ProgressJourneyStrings s;

  const _Way({required this.way, required this.s});

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LinearProgressIndicator(
          value: way.share,
          minHeight: 8,
          borderRadius: BorderRadius.circular(8),
          color: AppColors.success,
          backgroundColor: context.barTrack,
        ),
        const SizedBox(height: 6),
        Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [
          Text(s.wayDone(way), style: small),
          Text(s.yourTarget(way), style: small),
        ]),
      ]),
    );
  }
}
