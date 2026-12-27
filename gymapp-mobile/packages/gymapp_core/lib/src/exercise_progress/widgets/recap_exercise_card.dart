import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';
import '../exercise_insights.dart';
import '../exercise_progress_model.dart';
import '../exercise_progress_strings.dart';
import '../progress_amounts.dart';
import '../recap_strings.dart';
import '../session_insights.dart';
import '../session_strings.dart';
import 'exercise_sparkline.dart';
import '../../theme/surface_tones.dart';
import '../session_detail_strings.dart';

/// One exercise of a logged session: the top set big, the change since last time, today against
/// last time as two bars, and the set-by-set table folded behind "3 sets ▾".
class RecapExerciseCard extends StatefulWidget {
  final SessionExerciseRow row;
  final ExerciseProgressStrings strings;
  final bool showTrend;

  const RecapExerciseCard({super.key, required this.row, required this.strings, this.showTrend = false});

  @override
  State<RecapExerciseCard> createState() => _RecapExerciseCardState();
}

class _RecapExerciseCardState extends State<RecapExerciseCard> {
  bool _open = false;

  ExerciseEntryModel? get _previous {
    final row = widget.row;
    final entries = row.exercise.entries;
    final i = entries.indexWhere((e) => (mutOn(868) ? (e.sessionId != row.entry.sessionId) : (e.sessionId == row.entry.sessionId)));
    return (mutOn(869) ? (entries.take(i < 0 ? 0 : i).where((e) => e.isTimed == row.entry.isTimed).firstOrNull) : ((mutOn(870) ? (entries.skip(i < 0 ? 0 : i)) : (entries.take((mutOn(871) ? (i <= 0) : mutOn(872) ? (i >= 0) : (i < 0)) ? 0 : i))).where((e) => (mutOn(873) ? (e.isTimed != row.entry.isTimed) : (e.isTimed == row.entry.isTimed))).lastOrNull));
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final row = widget.row;
    final entry = row.entry;
    final text = Theme.of(context).textTheme;
    final previous = _previous;
    final setCount = (mutOn(874) ? (!(entry.setEntries.isEmpty)) : mutOn(875) ? (entry.setEntries.isNotEmpty) : (entry.setEntries.isEmpty)) ? entry.sets : entry.setEntries.length;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(row.exercise.displayName(strings.isArabic),
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              ),
              DeltaChip(delta: row.delta, strings: strings),
            ],
          ),
          const SizedBox(height: 6),
          Text(_topLine(entry), style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          if ((mutOn(876) ? (!(_comparable(previous, entry))) : (_comparable(previous, entry)))) ...[
            const SizedBox(height: 8),
            _CompareBars(today: entry.weight!, before: previous!.weight!, strings: strings),
          ],
          if ((mutOn(877) ? (setCount >= 0) : mutOn(878) ? (setCount <= 0) : (setCount > 0)))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: Key('recap_sets_toggle_${row.exercise.key}'),
                style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                onPressed: () => setState(() => _open = (mutOn(879) ? (_open) : (!_open))),
                icon: Icon((mutOn(880) ? (!(_open)) : (_open)) ? Icons.expand_less : Icons.expand_more, size: 18),
                label: Text(strings.setsToggle(setCount, _open)),
              ),
            ),
          if ((mutOn(881) ? (!(_open)) : (_open))) _SetsTable(entry: entry, previous: previous, strings: strings),
          for (final note in strings.setNotes(entry)) _Note(note),
          if ((mutOn(882) ? (!(entry.notes?.trim().isNotEmpty ?? false)) : ((mutOn(883) ? (entry.notes?.trim().isEmpty) : (entry.notes?.trim().isNotEmpty)) ?? (mutOn(884) ? (true) : (false))))) _Note('${strings.coachNote}: ${entry.notes!.trim()}'),
          if ((mutOn(885) ? (!(widget.showTrend)) : (widget.showTrend))) _Trend(exercise: row.exercise, strings: strings),
        ],
      ),
    );
  }

  bool _comparable(ExerciseEntryModel? previous, ExerciseEntryModel entry) =>
      previous != null && (mutOn(890) ? (entry.isTimed) : (!entry.isTimed)) && (entry.weight ?? 0) > 0 && (previous.weight ?? 0) > 0;

  /// "80 × 6" (heaviest set), "45s" (longest hold), or the legacy summary line.
  String _topLine(ExerciseEntryModel e) {
    final strings = widget.strings;
    if ((mutOn(895) ? (!(e.isTimed)) : (e.isTimed))) return strings.duration(e.bestSeconds ?? e.totalSeconds ?? 0);
    final weighted = e.setEntries.where((s) => s.weight != null).toList();
    if ((mutOn(897) ? (!(weighted.isNotEmpty)) : mutOn(898) ? (weighted.isEmpty) : (weighted.isNotEmpty))) {
      final top = weighted.reduce((a, b) => (mutOn(899) ? (b.weight! >= a.weight!) : mutOn(900) ? (b.weight! <= a.weight!) : (b.weight! > a.weight!)) ? b : a);
      return strings.topSetValue(top.weight!, top.reps);
    }
    if (e.weight != null) return strings.topSetValue(e.weight!, int.tryParse((mutOn(902) ? (e.reps.split(',').last) : (e.reps.split(',').first)).trim()));
    return strings.entryLine(e);
  }
}

/// "+2.5 kg" as a small pill: green when up, blue first time, grey otherwise.
class DeltaChip extends StatelessWidget {
  final ExerciseDelta delta;
  final ExerciseProgressStrings strings;

  const DeltaChip({super.key, required this.delta, required this.strings});

  @override
  Widget build(BuildContext context) {
    final color = (mutOn(903) ? (!(delta.isUp)) : (delta.isUp)) ? AppColors.success : ((mutOn(904) ? (!(delta.isFirstTime)) : (delta.isFirstTime)) ? AppColors.info : AppColors.grey600);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
      child: Text(strings.delta(delta),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w800)),
    );
  }
}

class _CompareBars extends StatelessWidget {
  final double today;
  final double before;
  final ExerciseProgressStrings strings;

  const _CompareBars({required this.today, required this.before, required this.strings});

  @override
  Widget build(BuildContext context) {
    final max = (mutOn(905) ? (today >= before) : mutOn(906) ? (today <= before) : (today > before)) ? today : before;
    return Column(
      children: [
        _bar(context, strings.lastTime, before / max, before, AppColors.grey300),
        const SizedBox(height: 4),
        _bar(context, strings.thisSession, today / max, today, (mutOn(907) ? (today > before) : mutOn(908) ? (today < before) : (today >= before)) ? AppColors.success : AppColors.primary),
      ],
    );
  }

  Widget _bar(BuildContext context, String label, double fraction, double value, Color color) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        SizedBox(width: 92, child: Text(label, style: text.labelSmall?.copyWith(color: context.mutedText))),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: fraction.clamp(0.05, 1.0),
              minHeight: 8,
              backgroundColor: context.trackFill,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(strings.kg(value), style: text.labelSmall?.copyWith(fontWeight: FontWeight.w700)),
      ],
    );
  }
}

/// Set-by-set: today against the time before.
class _SetsTable extends StatelessWidget {
  final ExerciseEntryModel entry;
  final ExerciseEntryModel? previous;
  final ExerciseProgressStrings strings;

  const _SetsTable({required this.entry, required this.previous, required this.strings});

  /// Each set as "80 × 6", "12", or "45s"; legacy logs (no per-set rows) as one summary line.
  List<String> _sets(ExerciseEntryModel e) {
    if ((mutOn(909) ? (!(e.setEntries.isEmpty)) : mutOn(910) ? (e.setEntries.isNotEmpty) : (e.setEntries.isEmpty))) return [strings.entryLine(e)];
    return [
      for (final s in e.setEntries)
        if ((mutOn(911) ? (!(e.isTimed)) : (e.isTimed)))
          strings.duration(s.seconds ?? 0)
        else if (s.weight != null)
          strings.topSetValue(s.weight!, s.reps)
        else
          '${s.reps ?? 0}',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final today = _sets(entry);
    final before = previous == null ? const <String>[] : _sets(previous!);
    Widget head(String label) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(label, style: text.labelSmall?.copyWith(color: context.mutedText, fontWeight: FontWeight.w700)),
        );
    return Table(
      columnWidths: const {0: FixedColumnWidth(44), 1: FlexColumnWidth(), 2: FlexColumnWidth()},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(children: [head(strings.setColumn), head(strings.thisTimeColumn), head(strings.lastTimeColumn)]),
        for (var i = 0; i < today.length; i++)
          TableRow(children: [
            Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: _SetNumber(n: i + 1)),
            Text(today[i], style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text((mutOn(914) ? (i <= before.length) : mutOn(915) ? (i >= before.length) : (i < before.length)) ? before[i] : '-', style: text.bodyMedium?.copyWith(color: context.mutedText)),
          ]),
      ],
    );
  }
}

class _Trend extends StatelessWidget {
  final ExerciseHistoryModel exercise;
  final ExerciseProgressStrings strings;

  const _Trend({required this.exercise, required this.strings});

  @override
  Widget build(BuildContext context) {
    final trend = LeadChange.valuesOf(exercise, ExerciseLead.weight);
    final points = (mutOn(916) ? (trend.length >= 6) : mutOn(917) ? (trend.length <= 6) : (trend.length > 6)) ? trend.sublist(trend.length - 6) : trend;
    if ((mutOn(918) ? (points.length <= 2) : mutOn(919) ? (points.length >= 2) : (points.length < 2))) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 20),
        Text(strings.trendOver(points.length),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.mutedText)),
        const SizedBox(height: 6),
        ExerciseSparkline(values: points, color: AppColors.primary, height: 56),
      ],
    );
  }
}

class _SetNumber extends StatelessWidget {
  final int n;

  const _SetNumber({required this.n});

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: CircleAvatar(
          radius: 13,
          backgroundColor: context.trackFill,
          child: Text('$n',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.grey900, fontWeight: FontWeight.w700)),
        ),
      );
}

class _Note extends StatelessWidget {
  final String text;

  const _Note(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.mutedText)),
      );
}
