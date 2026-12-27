import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../theme/surface_tones.dart';
import '../../widgets/app_card.dart';
import '../progress_journey.dart';
import '../progress_journey_strings.dart';
import '../progress_metric.dart';

/// Every other measurement taken more than once, a line each: from, to, and the change. Green only
/// for a step towards the goal; the other way is told quietly.
class BodyChangesCard extends StatelessWidget {
  final List<MetricChange> changes;
  final ProgressJourneyStrings strings;

  const BodyChangesCard({super.key, required this.changes, required this.strings});

  @override
  Widget build(BuildContext context) => AppCard(
        key: const Key('body-changes'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(strings.restOfBody, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          for (final change in changes) _line(context, change),
        ]),
      );

  Widget _line(BuildContext context, MetricChange change) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(flex: 4, child: Text(strings.metric(change.metric), style: text.bodyMedium)),
        Expanded(flex: 5, child: Text(strings.fromTo(change), style: text.bodySmall)),
        Expanded(
          flex: 4,
          child: Text(
            strings.delta(change.deltaValue),
            textAlign: TextAlign.end,
            style: text.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: (mutOn(2092) ? (change.tone != ChangeTone.good) : (change.tone == ChangeTone.good)) ? context.goodText : context.mutedText,
            ),
          ),
        ),
      ]),
    );
  }
}
