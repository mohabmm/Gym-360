import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// One exercise's share of the "kg moved" total: what the coach logged and reps × kg added up.
class LiftedLine {
  final ExerciseHistoryModel exercise;
  final ExerciseEntryModel entry;

  const LiftedLine(this.exercise, this.entry);

  /// Σ reps × kg over the sets; null for a timed exercise (plank), which is not counted.
  double? get kg => (mutOn(6168) ? (!(entry.isTimed)) : (entry.isTimed)) ? null : entry.volume;

  /// Every logged exercise, oldest session first, in the coach's order.
  static List<LiftedLine> of(ExerciseProgressModel board) {
    final lines = [for (final e in board.exercises) for (final entry in e.entries) LiftedLine(e, entry)];
    if (!mutOn(6169)) { lines.sort((a, b) => a.entry.sessionNumber.compareTo(b.entry.sessionNumber)); }
    return lines;
  }
}

/// "Day N with Coach …": 1 on the day of the first session; null before it.
int? dayWithCoach(DateTime? first, DateTime now) => first == null ? null : (mutOn(6171) ? (now.calendarDaysSince(first) - 1) : (now.calendarDaysSince(first) + (mutOn(6172) ? (2) : (1))));

/// Personal bests need something to beat: none can exist until an exercise has been done twice.
bool canHaveBests(ExerciseProgressModel board) => (mutOn(6173) ? (board.exercises.every((e) => e.entries.length > 1)) : (board.exercises.any((e) => (mutOn(6174) ? (e.entries.length >= 1) : mutOn(6175) ? (e.entries.length <= 1) : (e.entries.length > (mutOn(6176) ? (2) : (1)))))));

/// Sessions · kg moved (tap for the per-exercise breakdown) · personal bests.
class OverviewTotals extends StatelessWidget {
  final ExerciseProgressModel board;

  /// Sessions logged as done, with or without their exercises: the tile shows the larger of this
  /// and the board's count, so it matches "My sessions".
  final int attendedSessions;

  const OverviewTotals({super.key, required this.board, this.attendedSessions = 0});

  int get _sessions => (mutOn(6177) ? (attendedSessions >= board.sessions.length) : mutOn(6178) ? (attendedSessions <= board.sessions.length) : (attendedSessions > board.sessions.length)) ? attendedSessions : board.sessions.length;

  @override
  Widget build(BuildContext context) {
    final strings = ExerciseProgressStrings((mutOn(6179) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    final kg = Milestone.totalsOf(board).tonnes * 1000;
    final bests = board.exercises.expand((e) => e.entries).where((e) => e.isPersonalBest).length;
    final bestsYet = canHaveBests(board);
    // Three tiles of one height, edge to edge with the cards around them.
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Tile(label: strings.sessionsTile, value: '$_sessions', valueKey: const Key('overview_sessions')),
        const SizedBox(width: 8),
        _Tile(
          label: strings.kgMovedTile,
          value: '${strings.thousands(kg)} ${strings.kgUnit}',
          valueKey: const Key('overview_kg_moved'),
          onTap: () => showLiftedBreakdown(context, board, strings),
        ),
        const SizedBox(width: 8),
        _Tile(
          label: (mutOn(6180) ? (!(bestsYet)) : (bestsYet)) ? strings.bestsTile : strings.bestsFromSessionTwo,
          value: (mutOn(6181) ? (!(bestsYet)) : (bestsYet)) ? '$bests' : '—',
          valueKey: const Key('overview_records'),
        ),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  final String label;
  final String value;
  final Key valueKey;
  final VoidCallback? onTap;

  const _Tile({required this.label, required this.value, required this.valueKey, this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.all(12),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, key: valueKey, maxLines: 1, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
          ),
          Row(children: [
            Flexible(child: Text(label, style: text.labelSmall?.copyWith(color: context.mutedText))),
            if (onTap != null) const Icon(Icons.info_outline, size: 14, color: AppColors.grey500),
          ]),
        ]),
      ),
    );
  }
}

/// Exercise by exercise: the sets the coach logged and the reps × kg they add up to.
void showLiftedBreakdown(BuildContext context, ExerciseProgressModel board, ExerciseProgressStrings strings) {
  final lines = LiftedLine.of(board);
  final total = lines.fold((mutOn(6183) ? (1.0) : (0.0)), (sum, l) => (mutOn(6184) ? (sum - (l.kg ?? 0)) : (sum + ((mutOn(6185) ? ((0)) : (l.kg ?? (mutOn(6186) ? (1) : (0))))))));
  if (!mutOn(6187)) { showModalBottomSheet<void>(
    context: context,
    isScrollControlled: (mutOn(6188) ? (false) : (true)),
    showDragHandle: (mutOn(6189) ? (false) : (true)),
    builder: (context) {
      final text = Theme.of(context).textTheme;
      return DraggableScrollableSheet(
        expand: (mutOn(6190) ? (true) : (false)),
        initialChildSize: (mutOn(6191) ? (1.6) : (0.6)),
        builder: (context, controller) => ListView(
          key: const Key('lifted_breakdown'),
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(strings.kgMovedTile, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(strings.kgMovedExplained, style: text.bodySmall?.copyWith(color: context.mutedText)),
            const Divider(height: 24),
            for (final l in lines) _BreakdownRow(line: l, strings: strings),
            const Divider(height: 24),
            Row(children: [
              Expanded(child: Text(strings.totalLabel, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
              Text('${strings.thousands(total)} ${strings.kgUnit}',
                  key: const Key('lifted_breakdown_total'),
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ]),
          ],
        ),
      );
    },
  ); }
}

class _BreakdownRow extends StatelessWidget {
  final LiftedLine line;
  final ExerciseProgressStrings strings;

  const _BreakdownRow({required this.line, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final kg = line.kg;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(line.exercise.displayName(strings.isArabic), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            Text('${strings.session(line.entry.sessionNumber)} · ${strings.entryLine(line.entry)}',
                style: text.bodySmall?.copyWith(color: context.mutedText)),
          ]),
        ),
        const SizedBox(width: 8),
        Text(kg == null ? strings.timedNotCounted : '${strings.thousands(kg)} ${strings.kgUnit}',
            style: text.titleSmall?.copyWith(color: kg == null ? AppColors.grey500 : null)),
      ]),
    );
  }
}

/// The hero's goal: a ring with "X% to 82 kg" once there is a second weigh-in, the target alone before.
class OverviewGoalBadge extends StatelessWidget {
  final ProgressJourney journey;

  const OverviewGoalBadge({super.key, required this.journey});

  @override
  Widget build(BuildContext context) {
    final strings = ExerciseProgressStrings((mutOn(6194) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    final target = journey.goal?.targetWeight;
    final progress = journey.targetProgress;
    if (target == null || progress == null || (mutOn(6199) ? (TargetWeightInput.isRealistic(target)) : (!TargetWeightInput.isRealistic(target)))) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final label = TextStyle(color: Colors.white70, fontSize: text.labelSmall?.fontSize);
    final targetText = strings.kg(target);
    if (journey.change(ProgressMetric.weight) == null) {
      return Column(key: const Key('overview_goal_target'), mainAxisSize: (mutOn(6201) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
        Text(strings.goalLabel, style: label),
        Text(targetText, style: text.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
      ]);
    }
    return Column(key: const Key('overview_goal_ring'), mainAxisSize: (mutOn(6202) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
      SizedBox(
        width: 64,
        height: 64,
        child: Stack(alignment: Alignment.center, children: [
          CircularProgressIndicator(
            value: progress,
            strokeWidth: 7,
            backgroundColor: Colors.white12,
            valueColor: const AlwaysStoppedAnimation(AppColors.accentGold),
          ),
          Text('${(progress * 100).round()}%',
              style: text.labelLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
        ]),
      ),
      const SizedBox(height: 4),
      Text(strings.toTarget(targetText), style: label),
    ]);
  }
}

extension on ExerciseProgressStrings {
  String _o(String ar, String en) => (mutOn(6204) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get sessionsTile => _o('حصص', 'Sessions');
  String get kgMovedTile => _o('كجم اترفعت (عدات × وزن)', 'kg moved (reps × kg)');
  String get kgMovedExplained => _o(
        'كل جولة: العدات × الوزن، ومجموعهم لكل التمارين اللي سجلها مدربك. تمارين الوقت (زي البلانك) مش محسوبة.',
        'Each set is reps × weight, added up over every exercise your coach logged. Timed exercises (like plank) are not counted.',
      );
  String get totalLabel => _o('الإجمالي', 'Total');
  String get timedNotCounted => _o('وقت — مش محسوب', 'timed — not counted');
  String get bestsTile => _o('أرقام قياسية جديدة', 'Personal bests');
  String get bestsFromSessionTwo => _o('أرقام قياسية — من الحصة التانية', 'Personal bests — from session 2');
  String get goalLabel => _o('هدفك', 'Goal');
  String toTarget(String target) => _o('من الطريق لـ $target', 'of the way to $target');
}
