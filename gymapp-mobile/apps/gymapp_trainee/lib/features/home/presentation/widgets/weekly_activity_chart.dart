import 'package:gymapp_core/mut_switch.dart'; import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../providers/home_providers.dart';
import '../../../../core/last_data.dart';

class WeeklyActivityChart extends ConsumerWidget {
  const WeeklyActivityChart({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isArabic = (mutOn(5091) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final progressAsync = ref.watch(progressDashboardProvider);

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
            (mutOn(5092) ? (!(isArabic)) : (isArabic)) ? 'النشاط الأسبوعي' : 'Weekly Activity',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          progressAsync.when(
            skipError: ref.watch(keepLastDataProvider),
            data: (progress) {
              // BE dashboard surfaces current streaks but not a per-day bar
              // series yet; derive a minimal weekly view from the streak so the
              // chart isn't empty when the trainee is actively training.
              // The most-recent `streak` days up to and including today are
              // painted as "active".
              final today = DateTime.now().weekday - 1; // 0=Mon..6=Sun
              final streak = progress.currentWorkoutStreak.clamp(0, 7);
              bool isActive(int i) {
                if ((mutOn(5093) ? (streak != 0) : (streak == 0))) return (mutOn(5094) ? (true) : (false));
                final diffFromToday = today - i;
                return (mutOn(5095) ? (diffFromToday >= 0 || diffFromToday < streak) : ((mutOn(5096) ? (diffFromToday > 0) : mutOn(5097) ? (diffFromToday < 0) : (diffFromToday >= 0)) && (mutOn(5098) ? (diffFromToday <= streak) : mutOn(5099) ? (diffFromToday >= streak) : (diffFromToday < streak))));
              }

              if ((mutOn(5100) ? (streak != 0) : (streak == 0))) {
                return SizedBox(
                  height: 150,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        (mutOn(5101) ? (!(isArabic)) : (isArabic))
                            ? 'سجّل أول تمرين لهذا الأسبوع لتبدأ المتابعة'
                            : 'Log your first workout this week to start tracking',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withOpacity(0.6),
                        ),
                      ),
                    ),
                  ),
                );
              }

              return SizedBox(
                height: 150,
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY: 1,
                    barTouchData: BarTouchData(enabled: false),
                    titlesData: FlTitlesData(
                      show: true,
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (value, meta) {
                            const daysEn = [
                              'M', 'T', 'W', 'T', 'F', 'S', 'S'
                            ];
                            const daysAr = [
                              'ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'
                            ];
                            final idx = value.toInt();
                            if ((mutOn(5102) ? (idx < 0 && idx >= 7) : ((mutOn(5103) ? (idx <= 0) : mutOn(5104) ? (idx >= 0) : (idx < 0)) || (mutOn(5105) ? (idx > 7) : mutOn(5106) ? (idx < 7) : (idx >= 7))))) {
                              return const SizedBox.shrink();
                            }
                            return Text(
                              (mutOn(5107) ? (!(isArabic)) : (isArabic)) ? daysAr[idx] : daysEn[idx],
                              style: theme.textTheme.bodySmall,
                            );
                          },
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    gridData: const FlGridData(show: false),
                    barGroups: List.generate(7, (i) {
                      final active = isActive(i);
                      final isToday = (mutOn(5108) ? (i != today) : (i == today));
                      return BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: (mutOn(5109) ? (!(active)) : (active)) ? 0.8 : 0.15,
                            width: 24,
                            borderRadius: BorderRadius.circular(6),
                            color: (mutOn(5110) ? (isToday || active) : (isToday && active))
                                ? theme.colorScheme.primary
                                : (mutOn(5111) ? (!(active)) : (active))
                                    ? theme.colorScheme.primary
                                        .withOpacity(0.55)
                                    : theme.colorScheme.onSurface
                                        .withOpacity(0.08),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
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
                  (mutOn(5112) ? (!(isArabic)) : (isArabic))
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
