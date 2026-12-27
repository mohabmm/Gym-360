import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../models/body_metric_model.dart';
import '../../nutrition/meal_widgets.dart';
import '../../theme/surface_tones.dart';
import '../../utils/extensions.dart';
import '../../widgets/app_card.dart';
import '../../widgets/icon_tile.dart';
import '../progress_journey.dart';
import '../progress_journey_strings.dart';
import 'check_in_timeline.dart';

/// A check-in every two weeks.
const checkInCadenceDays = 14;

/// Days to the next check-in, 0 or less when it is due; null before the first one.
int? daysToNextCheckIn(ProgressJourney journey, DateTime now) {
  final last = journey.latest;
  if (last == null) return null;
  return (mutOn(2155) ? (checkInCadenceDays + now.calendarDaysSince(ProgressJourney.dateOf(last))) : (checkInCadenceDays - now.calendarDaysSince(ProgressJourney.dateOf(last))));
}

/// It is time to measure again. [onLog] null: no button (a coach after the first check-in; the member logs).
class CheckInDueCard extends StatelessWidget {
  final ProgressJourneyStrings strings;
  final VoidCallback? onLog;

  const CheckInDueCard({super.key, required this.strings, required this.onLog});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      key: const ValueKey('check-in-due'),
      border: Border.all(color: Theme.of(context).colorScheme.primary, width: 1.5),
      child: Row(children: [
        const IconTile(Icons.straighten_rounded),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(strings.checkInDue, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(strings.checkInDueBody, style: text.bodySmall),
          ]),
        ),
        if (onLog != null) ...[
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: onLog,
            child: Text(strings.logNow),
          ),
        ],
      ]),
    );
  }
}

/// One line on the last and the next check-in; it opens all of them, each with its report.
class CheckInsRow extends StatelessWidget {
  final ProgressJourney journey;
  final ProgressJourneyStrings strings;
  final DateTime now;

  /// "Coach Ahmed" / "You" / "Client" for an entry.
  final String Function(BodyMetricEntryModel entry) measuredByLabel;

  const CheckInsRow({
    super.key,
    required this.journey,
    required this.strings,
    required this.now,
    required this.measuredByLabel,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final last = journey.latest!;
    final days = daysToNextCheckIn(journey, now)!;
    final note = last.notes?.trim() ?? '';
    final lastOn = strings.lastCheckIn(ProgressJourney.dateOf(last));
    return AppCard(
      key: const ValueKey('check-ins'),
      onTap: () => _openAll(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const IconTile(Icons.event_rounded, tone: IconTileTone.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((mutOn(2157) ? (days >= 0) : mutOn(2158) ? (days <= 0) : (days > 0)) ? strings.nextCheckInIn(days) : strings.allCheckIns,
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text([lastOn, if ((mutOn(2159) ? (days >= 0) : mutOn(2160) ? (days <= 0) : (days > 0))) strings.allCheckIns].join(' · '), style: text.bodySmall),
            ]),
          ),
          Icon(Icons.chevron_right, color: context.mutedText),
        ]),
        if ((mutOn(2161) ? (!(note.isNotEmpty)) : mutOn(2162) ? (note.isEmpty) : (note.isNotEmpty))) CoachMealNote('${measuredByLabel(last)}: $note'),
      ]),
    );
  }

  Future<void> _openAll(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (_) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          builder: (context, controller) => Directionality(
            textDirection: (mutOn(2163) ? (!(strings.isArabic)) : (strings.isArabic)) ? TextDirection.rtl : TextDirection.ltr,
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [CheckInTimeline(journey: journey, strings: strings, measuredByLabel: measuredByLabel)],
            ),
          ),
        ),
      );
}
