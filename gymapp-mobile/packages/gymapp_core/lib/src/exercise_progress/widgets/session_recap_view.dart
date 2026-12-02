import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';
import '../exercise_insights.dart';
import '../exercise_progress_model.dart';
import '../exercise_progress_strings.dart';
import '../progress_stats.dart';
import '../progress_strings.dart';
import '../session_insights.dart';
import '../session_strings.dart';
import '../session_summary_model.dart';
import 'exercise_sparkline.dart';
import 'session_feed.dart';

/// One logged session read back in full: the numbers, any record, every exercise set by set
/// against last time, the top lift's trend and the coach's recap. [actions] sit at the bottom
/// (the member app's "Book next session" / renew).
class SessionRecapView extends StatelessWidget {
  final ExerciseProgressModel board;
  final SessionSummaryModel session;
  final ExerciseProgressStrings strings;
  final Widget? actions;

  const SessionRecapView({super.key, required this.board, required this.session, required this.strings, this.actions});

  @override
  Widget build(BuildContext context) {
    final highlights = SessionHighlights.of(board, session);
    final record = highlights.recap.rows.where((r) => r.entry.isPersonalBest).firstOrNull;
    final trendRow = record ?? highlights.topRow;
    final recap = session.coachRecap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(highlights: highlights, strings: strings),
        const SizedBox(height: 14),
        if (record != null) ...[_RecordBanner(row: record, strings: strings), const SizedBox(height: 12)],
        for (final row in highlights.recap.rows)
          _ExerciseTable(row: row, strings: strings, showTrend: identical(row, trendRow)),
        if (recap != null && (recap.hasFeedback || recap.hasFocus)) _CoachRecapCard(recap: recap, strings: strings),
        if (actions != null) ...[const SizedBox(height: 4), actions!],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final SessionHighlights highlights;
  final ExerciseProgressStrings strings;

  const _Header({required this.highlights, required this.strings});

  @override
  Widget build(BuildContext context) {
    final s = highlights.recap.session;
    final text = Theme.of(context).textTheme;
    final pct = highlights.volumeChangePercent;
    final effort = s.coachRecap?.effortRating ?? 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.secondary, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [strings.longDate(s.date), strings.session(s.sessionNumber), if (s.isTrialSession) strings.trial].join(' · '),
            style: text.bodySmall?.copyWith(color: const Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 4),
          Text(strings.dayLabel(s.dayLabel), style: text.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
          if (highlights.muscles.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final m in highlights.muscles) _DarkChip(label: strings.muscle(m))]),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              _HeaderStat(
                label: strings.volume,
                value: highlights.totals.volume > 0 ? strings.thousands(highlights.totals.volume) : '-',
                note: pct == null ? null : '${pct >= 0 ? '▲' : '▼'} ${pct.abs().round()}%',
                noteColor: (pct ?? 0) >= 0 ? const Color(0xFF6EE7A8) : const Color(0xFFFCD34D),
              ),
              _HeaderStat(label: strings.sessionLength, value: s.durationMinutes == null ? '-' : strings.minutesShort(s.durationMinutes!)),
              _HeaderStat(label: strings.sets, value: '${highlights.totals.sets}'),
              _HeaderStat(label: strings.effort, value: effort > 0 ? strings.effortOutOf(effort) : '-', note: effort > 0 ? strings.byCoach : null),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderStat extends StatelessWidget {
  final String label;
  final String value;
  final String? note;
  final Color noteColor;

  const _HeaderStat({required this.label, required this.value, this.note, this.noteColor = const Color(0xFFCBD5E1)});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        margin: const EdgeInsetsDirectional.only(end: 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: text.labelSmall?.copyWith(color: const Color(0xFF94A3B8)), maxLines: 1, overflow: TextOverflow.ellipsis),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(value, style: text.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
            ),
            if (note != null) Text(note!, style: text.labelSmall?.copyWith(color: noteColor, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _DarkChip extends StatelessWidget {
  final String label;

  const _DarkChip({required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.white)),
      );
}

class _RecordBanner extends StatelessWidget {
  final SessionExerciseRow row;
  final ExerciseProgressStrings strings;

  const _RecordBanner({required this.row, required this.strings});

  /// The best earlier time the exercise was done the same way (kilos, or longest hold).
  ExerciseEntryModel? _bestBefore() {
    final timed = row.entry.isTimed;
    double metric(ExerciseEntryModel e) => (timed ? e.bestSeconds?.toDouble() : e.weight) ?? 0;
    final before = row.exercise.entries.takeWhile((e) => e.sessionId != row.entry.sessionId).where((e) => e.isTimed == timed);
    return before.isEmpty ? null : before.reduce((a, b) => metric(b) > metric(a) ? b : a);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final record = PersonalRecord(exercise: row.exercise, entry: row.entry);
    final previous = _bestBefore();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.accentGold, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          const CircleAvatar(radius: 24, backgroundColor: AppColors.secondary, child: Icon(Icons.emoji_events, color: AppColors.accentGold)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strings.newPersonalRecord, style: text.labelMedium?.copyWith(color: const Color(0xFF3B2E05), fontWeight: FontWeight.w800)),
                Text(
                  '${row.exercise.displayName(strings.isArabic)} ${strings.recordValue(record)}',
                  style: text.titleMedium?.copyWith(color: AppColors.grey900, fontWeight: FontWeight.w800),
                ),
                if (previous != null)
                  Text(
                    strings.previousBest(strings.recordValue(PersonalRecord(exercise: row.exercise, entry: previous))),
                    style: text.bodySmall?.copyWith(color: const Color(0xFF3B2E05)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Bench press · +5 kg" then a set-by-set table: today against the time before.
class _ExerciseTable extends StatelessWidget {
  final SessionExerciseRow row;
  final ExerciseProgressStrings strings;
  final bool showTrend;

  const _ExerciseTable({required this.row, required this.strings, required this.showTrend});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final entry = row.entry;
    final previous = _previous();
    final today = _sets(entry);
    final before = previous == null ? const <String>[] : _sets(previous);
    final trend = LeadChange.valuesOf(row.exercise, ExerciseLead.weight);
    final points = trend.length > 6 ? trend.sublist(trend.length - 6) : trend;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(row.exercise.displayName(strings.isArabic), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
              DeltaText(delta: row.delta, strings: strings),
            ],
          ),
          const SizedBox(height: 8),
          Table(
            columnWidths: const {0: FixedColumnWidth(44), 1: FlexColumnWidth(), 2: FlexColumnWidth()},
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(children: [_head(strings.setColumn, text), _head(strings.todayColumn, text), _head(strings.lastTimeColumn, text)]),
              for (var i = 0; i < today.length; i++)
                TableRow(children: [
                  Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: _SetNumber(n: i + 1)),
                  Text(today[i], style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                  Text(i < before.length ? before[i] : '-', style: text.bodyMedium?.copyWith(color: AppColors.grey500)),
                ]),
            ],
          ),
          for (final note in strings.setNotes(entry)) _Note(note),
          if (entry.notes?.trim().isNotEmpty ?? false) _Note('${strings.coachNote}: ${entry.notes!.trim()}'),
          if (showTrend && points.length >= 2) ...[
            const Divider(height: 20),
            Text(strings.trendOver(points.length), style: text.labelSmall?.copyWith(color: AppColors.grey500)),
            const SizedBox(height: 6),
            ExerciseSparkline(values: points, color: AppColors.primary, height: 56),
          ],
        ],
      ),
    );
  }

  ExerciseEntryModel? _previous() {
    final entries = row.exercise.entries;
    final i = entries.indexWhere((e) => e.sessionId == row.entry.sessionId);
    return entries.take(i < 0 ? 0 : i).where((e) => e.isTimed == row.entry.isTimed).lastOrNull;
  }

  /// Each set as "80 × 6", "12", or "45s"; legacy logs (no per-set rows) as one summary line.
  List<String> _sets(ExerciseEntryModel e) {
    if (e.setEntries.isEmpty) return [strings.entryLine(e)];
    return [
      for (final s in e.setEntries)
        if (e.isTimed)
          strings.duration(s.seconds ?? 0)
        else if (s.weight != null)
          strings.topSetValue(s.weight!, s.reps)
        else
          '${s.reps ?? 0}',
    ];
  }

  Widget _head(String label, TextTheme text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(label, style: text.labelSmall?.copyWith(color: AppColors.grey500, fontWeight: FontWeight.w700)),
      );
}

/// "+2.5 kg" in green when it went up, grey otherwise.
class DeltaText extends StatelessWidget {
  final ExerciseDelta delta;
  final ExerciseProgressStrings strings;

  const DeltaText({super.key, required this.delta, required this.strings});

  @override
  Widget build(BuildContext context) => Text(
        strings.delta(delta),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: delta.isUp ? AppColors.success : (delta.isFirstTime ? AppColors.info : AppColors.grey600),
              fontWeight: FontWeight.w700,
            ),
      );
}

class _SetNumber extends StatelessWidget {
  final int n;

  const _SetNumber({required this.n});

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: CircleAvatar(
          radius: 13,
          backgroundColor: AppColors.grey100,
          child: Text('$n', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.grey900, fontWeight: FontWeight.w700)),
        ),
      );
}

class _Note extends StatelessWidget {
  final String text;

  const _Note(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.grey600)),
      );
}

class _CoachRecapCard extends StatelessWidget {
  final SessionCoachRecapModel recap;
  final ExerciseProgressStrings strings;

  const _CoachRecapCard({required this.recap, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.format_quote, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(child: Text(strings.coachRecap, style: text.labelMedium?.copyWith(color: AppColors.grey600, fontWeight: FontWeight.w700))),
              if (recap.effortRating > 0) EffortDots(rating: recap.effortRating, label: strings.effort),
            ],
          ),
          if (recap.hasFeedback) ...[const SizedBox(height: 6), Text(recap.feedback!, style: text.bodyMedium)],
          if (recap.hasFocus) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.grey100, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.nextSessionFocus, style: text.labelSmall?.copyWith(color: AppColors.grey500, fontWeight: FontWeight.w700)),
                  Text(recap.nextSessionFocus!, style: text.bodyMedium?.copyWith(color: AppColors.grey900, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
