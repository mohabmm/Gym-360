import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';
import '../exercise_progress_model.dart';
import '../exercise_progress_strings.dart';
import '../progress_stats.dart';
import '../progress_strings.dart';
import '../session_insights.dart';
import '../recap_strings.dart';
import '../session_strings.dart';
import '../session_summary_model.dart';
import 'recap_exercise_card.dart';
import 'session_feed.dart';
import '../../theme/surface_tones.dart';

/// One logged session read back in full, proof first: the kilos lifted (and vs last time), any
/// record (shareable), the coach's words and next focus, then every exercise (top set, change,
/// today vs last time; sets folded). [actions] sit at the bottom (the member app's feedback row,
/// trial strip / renew).
class SessionRecapView extends StatelessWidget {
  final ExerciseProgressModel board;
  final SessionSummaryModel session;
  final ExerciseProgressStrings strings;
  final Widget? actions;

  /// pt.voice_session_log: the coach's voice report card, shown right after the coach's words.
  final Widget? coachVoiceNote;

  /// Coach's display name for the coach card; "Your coach" without one.
  final String? coachName;

  /// Shows a Share button on the record banner (member app: share card).
  final VoidCallback? onShare;

  /// The member's own session: "Today you lifted" over the kilos and "What you did" over the
  /// exercises (the trainer app reads the same view about someone else).
  final bool forMember;

  const SessionRecapView({
    super.key,
    required this.board,
    required this.session,
    required this.strings,
    this.actions,
    this.coachVoiceNote,
    this.coachName,
    this.onShare,
    this.forMember = false,
  });

  @override
  Widget build(BuildContext context) {
    final highlights = SessionHighlights.of(board, session);
    final record = highlights.recap.rows.where((r) => r.entry.isPersonalBest).firstOrNull;
    final trendRow = record ?? highlights.topRow;
    final recap = session.coachRecap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(highlights: highlights, strings: strings, forMember: forMember),
        const SizedBox(height: 14),
        if (record != null) ...[_RecordBanner(row: record, strings: strings, onShare: onShare), const SizedBox(height: 12)],
        if (recap != null && ((mutOn(962) ? (recap.hasFeedback && recap.hasFocus) : (recap.hasFeedback || recap.hasFocus))))
          _CoachRecapCard(recap: recap, strings: strings, coachName: coachName),
        if (coachVoiceNote != null) coachVoiceNote!,
        if ((mutOn(964) ? (forMember || highlights.recap.rows.isNotEmpty) : (forMember && (mutOn(965) ? (highlights.recap.rows.isEmpty) : (highlights.recap.rows.isNotEmpty)))))
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: Text(strings.whatYouDid,
                key: const Key('recap_what_you_did'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
        for (final row in highlights.recap.rows)
          RecapExerciseCard(row: row, strings: strings, showTrend: identical(row, trendRow)),
        if (actions != null) ...[const SizedBox(height: 4), actions!],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final SessionHighlights highlights;
  final ExerciseProgressStrings strings;
  final bool forMember;

  const _Header({required this.highlights, required this.strings, this.forMember = false});

  @override
  Widget build(BuildContext context) {
    final s = highlights.recap.session;
    final text = Theme.of(context).textTheme;
    final pct = highlights.volumeChangePercent;
    final volume = highlights.totals.volume;
    final effort = s.coachRecap?.effortRating ?? 0;
    final rows = highlights.recap.rows;
    final cars = strings.sessionCars(volume);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.secondary, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [
              strings.longDate(s.date),
              strings.session(s.sessionNumber),
              if (s.durationMinutes != null) strings.minutesShort(s.durationMinutes!),
              if ((mutOn(968) ? (!(s.isTrialSession)) : (s.isTrialSession))) strings.trial,
            ].join(' · '),
            style: text.bodySmall?.copyWith(color: const Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 4),
          Text(strings.dayLabel(s.dayLabel), style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
          if ((mutOn(969) ? (!(highlights.muscles.isNotEmpty)) : mutOn(970) ? (highlights.muscles.isEmpty) : (highlights.muscles.isNotEmpty))) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final m in highlights.muscles) _DarkChip(label: strings.muscle(m))]),
          ],
          if ((mutOn(971) ? (volume >= 0) : mutOn(972) ? (volume <= 0) : (volume > 0))) ...[
            const SizedBox(height: 14),
            if ((mutOn(973) ? (!(forMember)) : (forMember)))
              Text(strings.todayYouLifted,
                  key: const Key('recap_today_you_lifted'),
                  style: text.labelLarge?.copyWith(color: const Color(0xFFCBD5E1), fontWeight: FontWeight.w600)),
            _VolumeHeadline(volume: volume, changePercent: pct, strings: strings, shortUnit: forMember),
            if (cars != null) Text(cars, key: const Key('recap_cars'), style: text.bodySmall?.copyWith(color: const Color(0xFFFCD34D))),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              _HeaderStat(label: strings.wentUp, value: strings.ofTotal(highlights.recap.improved, rows.length)),
              _HeaderStat(label: strings.sets, value: '${highlights.totals.sets}'),
              _HeaderStat(label: strings.effort, value: (mutOn(975) ? (effort >= 0) : mutOn(976) ? (effort <= 0) : (effort > 0)) ? strings.effortOutOf(effort) : '-', note: (mutOn(977) ? (effort >= 0) : mutOn(978) ? (effort <= 0) : (effort > 0)) ? strings.byCoach : null),
            ],
          ),
        ],
      ),
    );
  }
}

/// "4,820 kg lifted this session  ▲ 12% vs your last similar session".
class _VolumeHeadline extends StatelessWidget {
  final double volume;
  final double? changePercent;
  final ExerciseProgressStrings strings;

  /// "kg" alone, under a "Today you lifted" label.
  final bool shortUnit;

  const _VolumeHeadline({required this.volume, required this.changePercent, required this.strings, this.shortUnit = false});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final pct = changePercent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(strings.thousands(volume),
                key: const Key('recap_volume'),
                style: text.displaySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w900)),
            const SizedBox(width: 8),
            Flexible(child: Text((mutOn(979) ? (!(shortUnit)) : (shortUnit)) ? ((mutOn(980) ? (!(strings.isArabic)) : (strings.isArabic)) ? 'كجم' : 'kg') : strings.kgLifted, style: text.bodyMedium?.copyWith(color: const Color(0xFFCBD5E1)))),
          ],
        ),
        if (pct != null)
          Text(
            '${(mutOn(982) ? (pct > 0) : mutOn(983) ? (pct < 0) : (pct >= 0)) ? '▲' : '▼'} ${(mutOn(984) ? (pct.abs().floor()) : (pct.abs().round()))}% ${strings.vsLastSameDay}',
            style: text.labelMedium?.copyWith(
              color: (mutOn(985) ? (pct > 0) : mutOn(986) ? (pct < 0) : (pct >= 0)) ? const Color(0xFF6EE7A8) : const Color(0xFFFCD34D),
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
  }
}

class _HeaderStat extends StatelessWidget {
  final String label;
  final String value;
  final String? note;

  const _HeaderStat({required this.label, required this.value, this.note});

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
            if (note != null) Text(note!, style: text.labelSmall?.copyWith(color: const Color(0xFFCBD5E1), fontWeight: FontWeight.w600)),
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
  final VoidCallback? onShare;

  const _RecordBanner({required this.row, required this.strings, this.onShare});

  /// The best earlier time the exercise was done the same way (kilos, or longest hold).
  ExerciseEntryModel? _bestBefore() {
    final timed = row.entry.isTimed;
    double metric(ExerciseEntryModel e) => ((mutOn(988) ? (!(timed)) : (timed)) ? e.bestSeconds?.toDouble() : e.weight) ?? 0;
    final before = row.exercise.entries.takeWhile((e) => (mutOn(989) ? (e.sessionId == row.entry.sessionId) : (e.sessionId != row.entry.sessionId))).where((e) => (mutOn(990) ? (e.isTimed != timed) : (e.isTimed == timed)));
    return (mutOn(991) ? (!(before.isEmpty)) : mutOn(992) ? (before.isNotEmpty) : (before.isEmpty)) ? null : before.reduce((a, b) => (mutOn(993) ? (metric(b) >= metric(a)) : mutOn(994) ? (metric(b) <= metric(a)) : (metric(b) > metric(a))) ? b : a);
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
          if (onShare != null)
            FilledButton.icon(
              key: const Key('recap_share_record'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.secondary, visualDensity: VisualDensity.compact),
              onPressed: onShare,
              icon: const Icon(Icons.ios_share, size: 16),
              label: Text(strings.share),
            ),
        ],
      ),
    );
  }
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
              color: (mutOn(997) ? (!(delta.isUp)) : (delta.isUp)) ? AppColors.success : ((mutOn(998) ? (!(delta.isFirstTime)) : (delta.isFirstTime)) ? AppColors.info : AppColors.grey600),
              fontWeight: FontWeight.w700,
            ),
      );
}

class _CoachRecapCard extends StatelessWidget {
  final SessionCoachRecapModel recap;
  final ExerciseProgressStrings strings;
  final String? coachName;

  const _CoachRecapCard({required this.recap, required this.strings, this.coachName});

  String get _initials {
    final parts = (coachName ?? '').trim().split(RegExp(r'\s+')).where((p) => (mutOn(999) ? (p.isEmpty) : (p.isNotEmpty))).toList();
    if ((mutOn(1000) ? (!(parts.isEmpty)) : mutOn(1001) ? (parts.isNotEmpty) : (parts.isEmpty))) return '';
    return (mutOn(1002) ? (parts.skip(2)) : (parts.take(2))).map((p) => (mutOn(1003) ? (p.characters.first.toLowerCase()) : ((mutOn(1004) ? (p.characters.last) : (p.characters.first)).toUpperCase()))).join();
  }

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
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                child: (mutOn(1005) ? (!(_initials.isEmpty)) : mutOn(1006) ? (_initials.isNotEmpty) : (_initials.isEmpty))
                    ? const Icon(Icons.format_quote, color: AppColors.primary, size: 18)
                    : Text(_initials, style: text.labelLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(coachName == null ? strings.coachRecap : strings.coachLabel(coachName),
                        key: const Key('recap_coach_name'), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    if (coachName != null)
                      Text(strings.coachRecap, style: text.labelSmall?.copyWith(color: context.mutedText)),
                  ],
                ),
              ),
              if ((mutOn(1009) ? (recap.effortRating >= 0) : mutOn(1010) ? (recap.effortRating <= 0) : (recap.effortRating > 0))) EffortDots(rating: recap.effortRating, label: strings.effort),
            ],
          ),
          if ((mutOn(1011) ? (!(recap.hasFeedback)) : (recap.hasFeedback))) ...[const SizedBox(height: 8), Text('“${recap.feedback!}”', style: text.bodyLarge?.copyWith(fontStyle: FontStyle.italic))],
          if ((mutOn(1012) ? (!(recap.hasFocus)) : (recap.hasFocus))) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: context.trackFill, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.nextSessionFocus, style: text.labelSmall?.copyWith(color: context.mutedText, fontWeight: FontWeight.w700)),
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
