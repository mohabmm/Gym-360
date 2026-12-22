import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../providers/pt_providers.dart';

bool _ar(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

/// Picks the Arabic or the English wording for the screen's language.
String Function(String ar, String en) _sayIn(BuildContext context) {
  final ar = _ar(context);
  return (arabic, english) => ar ? arabic : english;
}

/// Headline PT numbers: conversion, renewals, sessions logged, trials. Two tiles a row, each
/// as tall as its text needs, so large system text never clips.
class PtTotalsGrid extends StatelessWidget {
  final PtDashboard dashboard;
  const PtTotalsGrid({super.key, required this.dashboard});

  @override
  Widget build(BuildContext context) {
    final say = _sayIn(context);
    final t = dashboard.totals;
    final tiles = [
      _NumberTile(
          label: say('تحويل التجربة لاشتراك', 'Trial → paid'),
          value: '${t.conversionRate.toStringAsFixed(0)}%',
          icon: Icons.trending_up,
          color: AppColors.success),
      _NumberTile(label: say('التجديدات', 'Renewals'), value: '${t.renewals}', icon: Icons.autorenew, color: AppColors.info),
      _NumberTile(
          label: say('الحصص المسجلة', 'Sessions logged'),
          value: '${t.sessionsLogged}',
          icon: Icons.fitness_center,
          color: AppColors.primary),
      _NumberTile(
          label: say('تجارب شغالة', 'Active trials'),
          value: '${dashboard.activeTrials}',
          icon: Icons.hourglass_bottom,
          color: AppColors.warning),
    ];
    return Column(children: [
      _TileRow(tiles[0], tiles[1]),
      const SizedBox(height: 10),
      _TileRow(tiles[2], tiles[3]),
    ]);
  }
}

class _TileRow extends StatelessWidget {
  final Widget first;
  final Widget second;
  const _TileRow(this.first, this.second);

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: first),
          const SizedBox(width: 10),
          Expanded(child: second),
        ]),
      );
}

/// One headline number: the figure large, what it counts under it.
class _NumberTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _NumberTile({required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(label, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500)),
        ],
      ),
    );
  }
}

class PtCoachTile extends StatelessWidget {
  final PtCoachRow row;
  const PtCoachTile({super.key, required this.row});

  @override
  Widget build(BuildContext context) {
    final say = _sayIn(context);
    final theme = Theme.of(context);
    final rate = '${row.conversionRate.toStringAsFixed(0)}%';
    final converted = ltr('${row.trialsConverted}/${row.trialsFinished}');
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(row.trainerName.isEmpty ? say('مدرب', 'Coach') : row.trainerName,
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            DeskPill(say('التحويل $converted ($rate)', 'Converted $converted ($rate)'), color: AppColors.success),
            DeskPill(say('تجديدات: ${row.renewals}', 'Renewals: ${row.renewals}'), color: AppColors.info),
            DeskPill(say('باقات جديدة: ${row.newPaidPackages}', 'New packages: ${row.newPaidPackages}'),
                color: AppColors.grey600),
            DeskPill(say('حصص: ${row.sessionsLogged}', 'Sessions: ${row.sessionsLogged}'), color: AppColors.primary),
          ]),
        ],
      ),
    );
  }
}

/// Owner/manager summary card on the desk home (last 30 days).
class PtDashboardCard extends ConsumerWidget {
  const PtDashboardCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = _ar(context);
    return ref.watch(ptDashboardProvider(30)).when(
          data: (d) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(child: DeskSectionLabel(ar ? 'أرقام آخر 30 يوم' : 'Last 30 days')),
                TextButton(onPressed: () => context.push('/pt/dashboard'), child: Text(ar ? 'التفاصيل' : 'Details')),
              ]),
              PtTotalsGrid(dashboard: d),
            ],
          ),
          loading: () => const ShimmerCard(height: 160),
          error: (_, __) => const SizedBox.shrink(),
        );
  }
}
