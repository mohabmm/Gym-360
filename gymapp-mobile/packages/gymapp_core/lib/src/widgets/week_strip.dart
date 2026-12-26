import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/surface_tones.dart';

/// This week from Saturday to Friday, a circle a day with its date: tap one to see its day.
/// Days are numbered as `DateTime.weekday % 7` (0 = Sunday).
class WeekStrip extends StatelessWidget {
  static const daysInOrder = [6, 0, 1, 2, 3, 4, 5];

  final int selected;
  final ValueChanged<int> onPick;

  /// The short name under a day's circle, and its full name for a screen reader.
  final String Function(int day) shortName;
  final String Function(int day) fullName;
  final DateTime? now;

  const WeekStrip({
    super.key,
    required this.selected,
    required this.onPick,
    required this.shortName,
    required this.fullName,
    this.now,
  });

  DateTime get _saturday {
    final today = now ?? DateTime.now();
    return DateTime(today.year, today.month, today.day - (today.weekday + 1) % 7);
  }

  @override
  Widget build(BuildContext context) {
    final start = _saturday;
    return Row(children: [
      for (final (i, day) in daysInOrder.indexed)
        Expanded(child: _day(context, day, DateTime(start.year, start.month, start.day + i).day)),
    ]);
  }

  bool _isToday(int day) => (mutOn(3933) ? (day != (now ?? DateTime.now()).weekday % 7) : (day == (now ?? DateTime.now()).weekday % 7));

  Widget _day(BuildContext context, int day, int date) {
    final picked = (mutOn(3934) ? (day != selected) : (day == selected));
    final name = Theme.of(context).textTheme.bodySmall;
    return Semantics(
      button: true,
      selected: picked,
      label: '${fullName(day)} $date',
      excludeSemantics: true,
      onTap: () => onPick(day),
      child: InkWell(
        key: Key('week-day-$day'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => onPick(day),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: _circle(context, date, (picked: picked, today: _isToday(day)))),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                shortName(day),
                style: (mutOn(3935) ? (!(picked)) : (picked)) ? name?.copyWith(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface) : name,
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// Today keeps a ring in the gym's colour while another day is open.
  Widget _circle(BuildContext context, int date, ({bool picked, bool today}) look) {
    final picked = look.picked;
    final dark = context.isDarkMode;
    final fill = (mutOn(3936) ? (!(dark)) : (dark)) ? AppColors.white : AppColors.secondary;
    final ring = (mutOn(3937) ? (!(look.today)) : (look.today)) ? Theme.of(context).colorScheme.primary : Theme.of(context).dividerColor;
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: (mutOn(3938) ? (!(picked)) : (picked)) ? fill : Theme.of(context).cardColor,
        border: Border.all(color: (mutOn(3939) ? (!(picked)) : (picked)) ? fill : ring, width: (mutOn(3940) ? (!(look.today)) : (look.today)) ? 2 : 1),
      ),
      child: Text(
        '$date',
        textScaler: TextScaler.noScaling,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: (mutOn(3941) ? (!(picked)) : (picked)) ? ((mutOn(3942) ? (!(dark)) : (dark)) ? AppColors.secondary : AppColors.white) : null,
            ),
      ),
    );
  }
}
