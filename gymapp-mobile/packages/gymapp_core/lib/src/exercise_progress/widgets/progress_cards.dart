import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';
import '../exercise_progress_strings.dart';
import '../progress_stats.dart';
import '../progress_strings.dart';
import '../../theme/surface_tones.dart';
import '../progress_counts.dart';

/// The month as coloured squares: rest days grey, training days crimson by how hard they were.
class ConsistencyHeatmap extends StatelessWidget {
  /// A day's square and its number, from rest to hard: on the dark look the easier days are the
  /// darker ones, so a rest day is quiet there too.
  static const _onLight = [
    (Color(0xFFEEF1F5), Color(0xFF64748B)),
    (Color(0xFFF6C9D1), AppColors.primaryDark),
    (Color(0xFFD9566D), Colors.white),
    (AppColors.primary, Colors.white),
  ];
  static const _onDark = [
    (Color(0xFF2B384C), AppColors.grey300),
    (Color(0xFF5B2438), Colors.white),
    (Color(0xFF8F2039), Colors.white),
    (AppColors.primary, Colors.white),
  ];

  static List<(Color, Color)> _levels(BuildContext context) => context.isDarkMode ? _onDark : _onLight;

  final HeatmapMonth heatmap;
  final ExerciseProgressStrings strings;

  const ConsistencyHeatmap({super.key, required this.heatmap, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cells = [
      for (final h in strings.weekdayHeaders())
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(h, style: text.labelSmall?.copyWith(color: context.mutedText, fontWeight: FontWeight.w600)),
          ),
        ),
      for (final day in heatmap.days) _Day(day: day),
    ];
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(strings.consistency, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
              Text(strings.trainedDays(heatmap.trainedDays), style: text.bodySmall?.copyWith(color: context.mutedText)),
            ],
          ),
          const SizedBox(height: 12),
          // On a tablet the card is far wider than a phone: the day squares keep a
          // phone's size instead of growing with the card.
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: GridView.count(
                crossAxisCount: 7,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 1.1,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: cells,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _Legend(strings: strings),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  final HeatmapDay day;

  const _Day({required this.day});

  @override
  Widget build(BuildContext context) {
    final date = day.date;
    if (date == null) return const SizedBox.shrink();
    final (square, number) = ConsistencyHeatmap._levels(context)[day.level];
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(color: square, borderRadius: BorderRadius.circular(8)),
      child: Text(
        '${date.day}',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: number, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final ExerciseProgressStrings strings;

  const _Legend({required this.strings});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(color: context.mutedText);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(child: Text(strings.rest, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
        for (final (square, _) in ConsistencyHeatmap._levels(context))
          Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(color: square, borderRadius: BorderRadius.circular(3)),
          ),
        Flexible(child: Text(strings.hard, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
      ],
    );
  }
}

/// Gold tiles, one per personal record set this month.
class PersonalRecordWall extends StatelessWidget {
  static const tile = Color(0xFFFBF5E1);
  static const tileBorder = Color(0xFFEBD89A);
  static const tileLabel = Color(0xFF6B5310);

  final List<PersonalRecord> records;
  final ExerciseProgressStrings strings;

  const PersonalRecordWall({super.key, required this.records, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.emoji_events, size: 20, color: AppColors.accentGold),
            const SizedBox(width: 6),
            Expanded(child: Text(strings.recordsTitle(records.length), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [for (final r in records) SizedBox(width: width, child: _RecordTile(record: r, strings: strings))],
            );
          },
        ),
      ],
    );
  }
}

class _RecordTile extends StatelessWidget {
  final PersonalRecord record;
  final ExerciseProgressStrings strings;

  const _RecordTile({required this.record, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PersonalRecordWall.tile,
        border: Border.all(color: PersonalRecordWall.tileBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            record.exercise.displayName(strings.isArabic),
            style: text.labelMedium?.copyWith(color: PersonalRecordWall.tileLabel, fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(strings.recordValue(record), style: text.titleLarge?.copyWith(color: AppColors.grey900, fontWeight: FontWeight.w800)),
          Text(strings.recordGain(record), style: text.labelSmall?.copyWith(color: AppColors.success, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// Sets per muscle group this month, with a nudge for the group falling behind.
class MuscleBalanceCard extends StatelessWidget {
  final MuscleBalance balance;
  final ExerciseProgressStrings strings;
  final ProgressAudience audience;

  const MuscleBalanceCard({super.key, required this.balance, required this.strings, required this.audience});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final behind = balance.behind;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.muscleBalance, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text(strings.setsThisMonth, style: text.bodySmall?.copyWith(color: context.mutedText)),
          const SizedBox(height: 10),
          for (final g in balance.groups.take(6)) _MuscleBar(group: g, top: balance.topSets, strings: strings, lagging: g.key == behind),
          if (behind != null) ...[
            const SizedBox(height: 6),
            _Nudge(text: strings.behindNudge(behind, audience)),
          ],
        ],
      ),
    );
  }
}

class _MuscleBar extends StatelessWidget {
  final MapEntry<String, int> group;
  final int top;
  final ExerciseProgressStrings strings;
  final bool lagging;

  const _MuscleBar({required this.group, required this.top, required this.strings, required this.lagging});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 80, child: Text(strings.muscle(group.key), style: text.bodySmall)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: top == 0 ? 0 : group.value / top,
                minHeight: 10,
                backgroundColor: context.barTrack,
                color: lagging ? AppColors.warning : AppColors.primary,
              ),
            ),
          ),
          SizedBox(
            width: 32,
            child: Text('${group.value}', textAlign: TextAlign.end, style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _Nudge extends StatelessWidget {
  final String text;

  const _Nudge({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: const Color(0xFFFFF7ED), borderRadius: BorderRadius.circular(12)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline, size: 18, color: Color(0xFFC2410C)),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF7C2D12)))),
          ],
        ),
      );
}
