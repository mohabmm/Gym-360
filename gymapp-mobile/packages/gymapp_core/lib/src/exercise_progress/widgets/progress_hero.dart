import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../exercise_progress_strings.dart';
import '../progress_stats.dart';
import '../progress_amounts.dart';
import '../progress_counts.dart';
import '../progress_strings.dart';

/// Top of "My Progress": the month in four numbers on the navy band, with a month switcher and,
/// when the month is heavy enough, the "that's 12 cars" line.
class ProgressHero extends StatelessWidget {
  final MonthlyRecap recap;
  final WeeklyStreak streak;
  final ExerciseProgressStrings strings;
  final ProgressAudience audience;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const ProgressHero({
    super.key,
    required this.recap,
    required this.streak,
    required this.strings,
    required this.audience,
    this.onPrevious,
    this.onNext,
  });

  static const _muted = Color(0xFF94A3B8);
  static const _up = Color(0xFF6EE7A8);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(color: AppColors.secondary, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MonthBar(recap: recap, strings: strings, onPrevious: onPrevious, onNext: onNext),
          const SizedBox(height: 14),
          _tiles(),
          if ((mutOn(854) ? (recap.cars >= 0) : mutOn(855) ? (recap.cars <= 0) : (recap.cars > 0))) ...[
            const SizedBox(height: 12),
            _CarsLine(text: strings.carsLine(recap.cars, audience)),
          ],
        ],
      ),
    );
  }

  Widget _tiles() {
    final minutes = recap.minutes;
    final tiles = [
      _Tile(label: strings.coachedSessions, value: '${recap.sessions}', note: strings.sessionsVs(recap), noteColor: _noteColor(recap.sessionsChange)),
      _Tile(
        label: strings.totalLifted,
        value: strings.thousands(recap.volume),
        unit: strings.kgUnit,
        note: strings.volumeVs(recap),
        noteColor: _noteColor((recap.volumeChangePercent ?? 0).round()),
      ),
      _Tile(
        label: strings.weeklyStreak,
        icon: Icons.local_fire_department,
        value: '${streak.current}',
        unit: strings.weeks(streak.current),
        note: (mutOn(857) ? (streak.best >= 0) : mutOn(858) ? (streak.best <= 0) : (streak.best > 0)) ? strings.bestStreak(streak.best) : null,
      ),
      if (minutes != null && (mutOn(861) ? (recap.sessions >= 0) : mutOn(862) ? (recap.sessions <= 0) : (recap.sessions > 0)))
        _Tile(label: strings.timeTraining, value: strings.hoursMinutes(minutes), note: strings.averagePerSession(minutes, recap.sessions))
      else
        _Tile(label: strings.newRecords, value: '${recap.personalBests}', icon: Icons.emoji_events),
    ];
    return Column(
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: tiles[0]), const SizedBox(width: 10), Expanded(child: tiles[1])]),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: tiles[2]), const SizedBox(width: 10), Expanded(child: tiles[3])]),
      ],
    );
  }

  static Color _noteColor(int change) => (mutOn(863) ? (change >= 0) : mutOn(864) ? (change <= 0) : (change > 0)) ? _up : _muted;
}

class _MonthBar extends StatelessWidget {
  final MonthlyRecap recap;
  final ExerciseProgressStrings strings;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const _MonthBar({required this.recap, required this.strings, this.onPrevious, this.onNext});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(strings.monthlyRecap, style: text.labelMedium?.copyWith(color: ProgressHero._muted, fontWeight: FontWeight.w600)),
              Text(
                strings.monthTitle(recap.month),
                style: text.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        _RoundButton(icon: Icons.chevron_left, tooltip: strings.previousMonth, onPressed: onPrevious),
        const SizedBox(width: 6),
        _RoundButton(icon: Icons.chevron_right, tooltip: strings.nextMonth, onPressed: onNext),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const _RoundButton({required this.icon, required this.tooltip, this.onPressed});

  /// Chevrons mirror themselves in Arabic, so "previous" always points to the start side.
  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      color: Colors.white,
      disabledColor: const Color(0xFF475569),
      style: IconButton.styleFrom(
        minimumSize: const Size(44, 44),
        shape: const CircleBorder(side: BorderSide(color: Color(0x2EFFFFFF))),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final String label;
  final String value;
  final String? unit;
  final String? note;
  final Color noteColor;
  final IconData? icon;

  const _Tile({required this.label, required this.value, this.unit, this.note, this.noteColor = ProgressHero._muted, this.icon});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[Icon(icon, size: 14, color: AppColors.warning), const SizedBox(width: 4)],
              Flexible(child: Text(label, style: text.labelMedium?.copyWith(color: ProgressHero._muted), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: value, style: text.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                if (unit != null) TextSpan(text: ' $unit', style: text.titleSmall?.copyWith(color: const Color(0xFFCBD5E1))),
              ]),
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(note!, style: text.labelSmall?.copyWith(color: noteColor, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ],
      ),
    );
  }
}

class _CarsLine extends StatelessWidget {
  final String text;

  const _CarsLine({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            const Icon(Icons.directions_car_filled_outlined, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}
