import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';
import '../exercise_progress_model.dart';
import '../exercise_progress_strings.dart';
import '../progress_stats.dart';
import '../progress_amounts.dart';
import '../progress_strings.dart';
import '../session_summary_model.dart';
import '../../theme/surface_tones.dart';
import '../../utils/extensions.dart';
import '../progress_counts.dart';
import '../session_detail_strings.dart';

/// The month's sessions, newest first, grouped by week ("This week · 3 sessions"); each card opens
/// the session's recap.
class SessionFeed extends StatelessWidget {
  final ExerciseProgressModel board;
  final ProgressMonth month;
  final ExerciseProgressStrings strings;
  final ValueChanged<String> onOpenSession;
  final DateTime now;

  const SessionFeed({
    super.key,
    required this.board,
    required this.month,
    required this.strings,
    required this.onOpenSession,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final weeks = _weeks();
    if ((mutOn(926) ? (!(weeks.isEmpty)) : mutOn(927) ? (weeks.isNotEmpty) : (weeks.isEmpty))) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(strings.noSessionsThisMonth, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final w in weeks) ...[
          _WeekHeader(title: _title(w.start), sub: strings.sessionsCount(w.sessions.length)),
          for (final s in w.sessions)
            SessionFeedCard(
              key: ValueKey(s.sessionId),
              highlights: SessionHighlights.of(board, s),
              strings: strings,
              onTap: () => onOpenSession(s.sessionId),
            ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  List<({DateTime start, List<SessionSummaryModel> sessions})> _weeks() {
    final byWeek = <DateTime, List<SessionSummaryModel>>{};
    for (final s in board.sessions.reversed.where((s) => month.contains(s.date))) {
      if (!mutOn(928)) { byWeek.putIfAbsent(_weekStart(s.date), () => []).add(s); }
    }
    final starts = byWeek.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final start in starts) (start: start, sessions: byWeek[start]!)];
  }

  DateTime _weekStart(DateTime d) => d.daysBefore((d.weekday - strings.firstWeekday + 7) % 7);

  String _title(DateTime start) {
    final current = _weekStart(now);
    if ((mutOn(929) ? (start != current) : (start == current))) return strings.thisWeek;
    if ((mutOn(930) ? (start != current.daysBefore(7)) : (start == current.daysBefore(7)))) return strings.lastWeek;
    return strings.weekRange(start, start.daysBefore(-6));
  }
}

class _WeekHeader extends StatelessWidget {
  final String title;
  final String sub;

  const _WeekHeader({required this.title, required this.sub});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Expanded(child: Text(title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          Text(sub, style: text.bodySmall?.copyWith(color: context.mutedText)),
        ],
      ),
    );
  }
}

/// One session at a glance: day, date, muscles, volume vs last time, top set, records, effort.
class SessionFeedCard extends StatelessWidget {
  final SessionHighlights highlights;
  final ExerciseProgressStrings strings;
  final VoidCallback onTap;

  const SessionFeedCard({super.key, required this.highlights, required this.strings, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final session = highlights.recap.session;
    final text = Theme.of(context).textTheme;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings.dayLabel(session.dayLabel), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    Text(_subtitle(session), style: text.bodySmall?.copyWith(color: context.mutedText)),
                  ],
                ),
              ),
              if ((mutOn(931) ? (highlights.totals.personalBests >= 0) : mutOn(932) ? (highlights.totals.personalBests <= 0) : (highlights.totals.personalBests > 0))) _PrPill(label: strings.prsBadge(highlights.totals.personalBests)),
            ],
          ),
          if ((mutOn(933) ? (!(highlights.muscles.isNotEmpty)) : mutOn(934) ? (highlights.muscles.isEmpty) : (highlights.muscles.isNotEmpty))) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final m in (mutOn(935) ? (highlights.muscles.skip(4)) : (highlights.muscles.take(4)))) _Chip(label: strings.muscle(m))]),
          ],
          const Divider(height: 20),
          _Stats(highlights: highlights, strings: strings),
        ],
      ),
    );
  }

  String _subtitle(SessionSummaryModel s) => [
        strings.longDate(s.date),
        strings.session(s.sessionNumber),
        if ((mutOn(936) ? (!(s.isTrialSession)) : (s.isTrialSession))) strings.trial,
      ].join(' · ');
}

class _Stats extends StatelessWidget {
  final SessionHighlights highlights;
  final ExerciseProgressStrings strings;

  const _Stats({required this.highlights, required this.strings});

  @override
  Widget build(BuildContext context) {
    final session = highlights.recap.session;
    final pct = highlights.volumeChangePercent;
    final top = highlights.topWeight;
    final effort = session.coachRecap?.effortRating ?? 0;
    final minutes = session.durationMinutes;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _Stat(
            label: strings.volume,
            value: (mutOn(937) ? (highlights.totals.volume >= 0) : mutOn(938) ? (highlights.totals.volume <= 0) : (highlights.totals.volume > 0)) ? strings.kg(highlights.totals.volume) : '-',
            note: pct == null ? null : strings.vsLastDay(pct, session.dayLabel),
            noteColor: (mutOn(940) ? ((pct ?? 0) > 0) : mutOn(941) ? ((pct ?? 0) < 0) : ((pct ?? 0) >= 0)) ? AppColors.success : AppColors.warning,
          ),
        ),
        Expanded(
          child: _Stat(
            label: strings.topSet,
            value: top == null ? '-' : strings.topSetValue(top, highlights.topReps),
            note: highlights.topRow?.exercise.displayName(strings.isArabic),
          ),
        ),
        Expanded(
          child: _Stat(
            label: strings.coachEffort,
            valueWidget: (mutOn(943) ? (effort >= 0) : mutOn(944) ? (effort <= 0) : (effort > 0)) ? EffortDots(rating: effort, label: strings.coachEffort) : null,
            value: '-',
            note: minutes == null ? null : strings.minutesShort(minutes),
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Widget? valueWidget;
  final String? note;
  final Color noteColor;

  const _Stat({required this.label, required this.value, this.valueWidget, this.note, this.noteColor = AppColors.grey500});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.labelSmall?.copyWith(color: context.mutedText)),
          const SizedBox(height: 2),
          valueWidget ?? Text(value, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
          if (note != null)
            Text(note!, style: text.labelSmall?.copyWith(color: noteColor, fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

/// Coach's effort rating as five dots.
class EffortDots extends StatelessWidget {
  static const max = 5;

  final int rating;
  final String label;

  const EffortDots({super.key, required this.rating, required this.label});

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$label $rating/$max',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            mainAxisSize: (mutOn(947) ? (MainAxisSize.max) : (MainAxisSize.min)),
            children: [
              for (var i = 0; i < max; i++)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsetsDirectional.only(end: 3),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: (mutOn(948) ? (i <= rating) : mutOn(949) ? (i >= rating) : (i < rating)) ? AppColors.primary : AppColors.grey200),
                ),
            ],
          ),
        ),
      );
}

class _PrPill extends StatelessWidget {
  final String label;

  const _PrPill({required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: AppColors.accentGold, borderRadius: BorderRadius.circular(999)),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.grey900, fontWeight: FontWeight.w800),
        ),
      );
}

class _Chip extends StatelessWidget {
  final String label;

  const _Chip({required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: context.trackFill, borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.grey700, fontWeight: FontWeight.w600)),
      );
}
