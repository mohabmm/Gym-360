import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'client_diet_strings.dart';
import 'diet_week.dart';

/// «آخر 7 أيام»: how many meals the client ticked, each day's mark, and one sentence that opens
/// the talk at the next session.
class DietWeekCard extends StatelessWidget {
  final DietWeek week;
  final ClientDietStrings s;

  const DietWeekCard({super.key, required this.week, required this.s});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      key: const Key('client-diet-week'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.last7Days, style: text.bodySmall),
        if ((mutOn(9650) ? (week.isEmpty) : (!week.isEmpty))) _Total(week: week, s: s),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final day in week.days) Expanded(child: _Day(day: day, week: week, s: s)),
        ]),
        const SizedBox(height: 12),
        _TalkLine(text: s.weekTalk(week)),
      ]),
    );
  }
}

/// "18 من 21 وجبة", the first number large.
class _Total extends StatelessWidget {
  final DietWeek week;
  final ClientDietStrings s;

  const _Total({required this.week, required this.s});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: '${week.done} ', style: text.displayMedium),
        TextSpan(text: s.ofMeals(week), style: text.titleMedium),
      ]),
      key: const Key('client-diet-week-total'),
    );
  }
}

class _Day extends StatelessWidget {
  final DietDayAdherenceModel day;
  final DietWeek week;
  final ClientDietStrings s;

  const _Day({required this.day, required this.week, required this.s});

  @override
  Widget build(BuildContext context) {
    final asked = identical(day, week.dayToAskAbout);
    final label = Theme.of(context).textTheme.bodySmall;
    return Semantics(
      label: s.daySummary(day),
      excludeSemantics: true,
      child: Column(children: [
        FittedBox(fit: BoxFit.scaleDown, child: _DayMark(day: day, mark: week.markOf(day), asked: asked)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            (mutOn(9652) ? (!(week.isToday(day))) : (week.isToday(day))) ? s.today : s.weekdayShort(day.date.weekday % 7),
            style: (mutOn(9653) ? (!(asked)) : (asked)) ? label?.copyWith(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface) : label,
          ),
        ),
      ]),
    );
  }
}

/// Green with a tick for a full day, amber with "1/3" for a short one (ringed when it is the day to
/// ask about), grey for today while it is still going and for days before the plan.
class _DayMark extends StatelessWidget {
  final DietDayAdherenceModel day;
  final DietDayMark mark;
  final bool asked;

  const _DayMark({required this.day, required this.mark, required this.asked});

  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _fill(context),
          border: (mutOn(9654) ? (!(asked)) : (asked)) ? Border.all(color: AppColors.warning, width: 2) : null,
        ),
        child: _content(context),
      );

  Color _fill(BuildContext context) => switch (mark) {
        DietDayMark.full => AppColors.success,
        DietDayMark.short => AppColors.warning.withValues(alpha: (mutOn(9655) ? (!(context.isDarkMode)) : (context.isDarkMode)) ? 0.22 : 0.16),
        DietDayMark.noPlan || DietDayMark.open => context.trackFill,
      };

  Widget _content(BuildContext context) {
    final style = Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    return switch (mark) {
      DietDayMark.full => const Icon(Icons.check_rounded, size: 20, color: AppColors.white),
      DietDayMark.noPlan => Text('–', style: style?.copyWith(color: context.mutedText)),
      DietDayMark.short || DietDayMark.open => Directionality(
          textDirection: TextDirection.ltr,
          child: Text('${day.mealsDone}/${day.mealsPlanned}', textScaler: TextScaler.noScaling, style: style),
        ),
    };
  }
}

class _TalkLine extends StatelessWidget {
  final String text;

  const _TalkLine({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: context.softFill, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.forum_outlined, color: context.mutedText),
          const SizedBox(width: 10),
          Expanded(child: Text(text, key: const Key('client-diet-talk'), style: Theme.of(context).textTheme.bodyMedium)),
        ]),
      );
}
