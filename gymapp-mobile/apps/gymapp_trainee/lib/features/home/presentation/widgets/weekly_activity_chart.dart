import 'package:gymapp_core/mut_switch.dart'; import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../plan/presentation/trainee_plan_strings.dart';
import '../../../scheduling/domain/session_glance.dart';
import '../../../scheduling/presentation/providers/scheduling_providers.dart';
import '../../../../core/last_data.dart';

/// The days of this week the member trained with the coach, from the sessions the coach logged.
/// Not from the streak: that counts days in a row, so with a day off in between (three sessions a
/// week) it is 0 and the week looked empty.
class WeeklyActivityChart extends ConsumerWidget {
  /// "Now"; injectable for tests.
  final DateTime? now;

  const WeeklyActivityChart({super.key, this.now});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isArabic = (mutOn(5113) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final sessionsAsync = ref.watch(mySessionsAllProvider);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (mutOn(5114) ? (!(isArabic)) : (isArabic)) ? 'النشاط الأسبوعي' : 'Weekly Activity',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          sessionsAsync.when(
            skipError: ref.watch(keepLastDataProvider),
            data: (sessions) {
              final week = _Week.of(sessions, now ?? DateTime.now());
              return SizedBox(
                height: 150,
                child: (mutOn(5115) ? (!(week.trained.contains(true))) : (week.trained.contains((mutOn(5116) ? (false) : (true))))) ? _WeekBars(week: week, isArabic: isArabic) : _NothingYet(isArabic: isArabic),
              );
            },
            loading: () => const SizedBox(
              height: 150,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, __) => SizedBox(
              height: 150,
              child: Center(
                child: Text(
                  (mutOn(5117) ? (!(isArabic)) : (isArabic))
                      ? 'تعذر تحميل البيانات'
                      : 'Could not load data',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The gym's week, Saturday to Friday: which days had a session, and which one is today.
class _Week {
  final List<bool> trained;
  final int today;

  const _Week(this.trained, this.today);

  factory _Week.of(List<SessionModel> sessions, DateTime now) {
    final today = (mutOn(5118) ? ((now.weekday - DateTime.saturday + 7) * 7) : (((mutOn(5119) ? (now.weekday - DateTime.saturday - 7) : ((mutOn(5120) ? (now.weekday + DateTime.saturday) : (now.weekday - DateTime.saturday)) + (mutOn(5121) ? (8) : (7))))) % (mutOn(5122) ? (8) : (7))));
    final saturday = _day(now).subtract(Duration(days: today));
    final days = {for (final s in sessions.where(SessionsBook.isAttended)) _day(s.scheduledAt)};
    return _Week([for (var i = 0; i < 7; i++) days.contains(saturday.add(Duration(days: i)))], today);
  }

  /// The calendar day in UTC, so the nights Egypt moves its clocks do not shift the days.
  static DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
}

class _NothingYet extends StatelessWidget {
  final bool isArabic;

  const _NothingYet({required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          TraineePlanStrings(isArabic).resultsShowHere,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withOpacity(0.6)),
        ),
      ),
    );
  }
}

class _WeekBars extends StatelessWidget {
  static const _daysEn = ['S', 'S', 'M', 'T', 'W', 'T', 'F'];
  static const _daysAr = ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];
  static const _noTitles = AxisTitles(sideTitles: SideTitles(showTitles: false));

  final _Week week;
  final bool isArabic;

  const _WeekBars({required this.week, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: 1,
        barTouchData: BarTouchData(enabled: false),
        titlesData: FlTitlesData(
          topTitles: _noTitles,
          rightTitles: _noTitles,
          leftTitles: _noTitles,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) => Text(((mutOn(5123) ? (!(isArabic)) : (isArabic)) ? _daysAr : _daysEn)[value.toInt()], style: theme.textTheme.bodySmall),
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        gridData: const FlGridData(show: false),
        barGroups: [for (var day = 0; day < 7; day++) _bar(day, theme.colorScheme)],
      ),
    );
  }

  BarChartGroupData _bar(int day, ColorScheme colors) {
    final trained = week.trained[day];
    final color = (mutOn(5124) ? (!(trained)) : (trained))
        ? colors.primary.withOpacity((mutOn(5125) ? (day != week.today) : (day == week.today)) ? 1 : 0.55)
        : colors.onSurface.withOpacity(0.08);
    return BarChartGroupData(
      x: day,
      barRods: [BarChartRodData(toY: (mutOn(5126) ? (!(trained)) : (trained)) ? 0.8 : 0.15, width: 24, borderRadius: BorderRadius.circular(6), color: color)],
    );
  }
}
