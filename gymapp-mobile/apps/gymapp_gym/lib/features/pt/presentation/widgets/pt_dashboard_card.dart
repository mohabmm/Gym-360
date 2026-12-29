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

/// Headline PT numbers: packages sold, conversion, sessions logged, trials. Two tiles a row,
/// each as tall as its text needs, so large system text never clips.
class PtTotalsGrid extends StatelessWidget {
  final PtDashboard dashboard;
  const PtTotalsGrid({super.key, required this.dashboard});

  @override
  Widget build(BuildContext context) {
    final say = _sayIn(context);
    final t = dashboard.totals;
    final tiles = [
      // What the owner asks first: how many paid packages were sold, and how many of them
      // came from clients who bought again.
      _NumberTile(
          label: say('باقات اتباعت', 'Packages sold'),
          value: '${t.packagesSold}',
          note: say('منها تجديد: ${t.renewals}', 'incl. ${t.renewals} renewals'),
          icon: Icons.sell_outlined,
          color: AppColors.info),
      _NumberTile(
          label: say('اشتركوا بعد التجربة', 'Bought after trial'),
          value: '${t.conversionRate.toStringAsFixed(0)}%',
          icon: TrendIcons.up,
          color: AppColors.success),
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
      if (dashboard.money case final money?) ...[const SizedBox(height: 10), _MoneyTile(money)],
    ]);
  }
}

/// The money that came in, so the till can be counted against it at the end of the day.
class _MoneyTile extends StatelessWidget {
  final PeriodMoney money;
  const _MoneyTile(this.money);

  @override
  Widget build(BuildContext context) {
    final say = _sayIn(context);
    String egp(double amount) => moneyText(amount, isArabic: _ar(context));
    return SizedBox(
      width: double.infinity,
      child: _NumberTile(
        key: const ValueKey('period-money'),
        label: say('فلوس اتستلمت للباقات', 'Money received for packages'),
        value: egp(money.received),
        note: money.givenBack > 0
            ? say('رجع للأعضاء ${egp(money.givenBack)}، الصافي ${egp(money.kept)}',
                '${egp(money.givenBack)} given back, ${egp(money.kept)} kept')
            : null,
        icon: Icons.payments_outlined,
        color: AppColors.success,
      ),
    );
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

/// One headline number: the figure large, what it counts under it, and an optional small
/// [note] that breaks the figure down.
class _NumberTile extends StatelessWidget {
  final String label;
  final String value;
  final String? note;
  final IconData icon;
  final Color color;

  const _NumberTile({super.key, required this.label, required this.value, required this.icon, required this.color, this.note});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall?.copyWith(color: context.mutedText);
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: context.wordsIn(color), size: 18),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(label, style: small),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(note!, style: small?.copyWith(color: context.wordsIn(color), fontWeight: FontWeight.w700)),
          ],
        ],
      ),
    );
  }
}

/// One coach on the PT dashboard: the name, how many paid packages were sold under it (the
/// number the owner came for, so it is the large one), then what that number is made of and
/// the coach's other figures as small labels.
class PtCoachTile extends StatelessWidget {
  final PtCoachRow row;
  const PtCoachTile({super.key, required this.row});

  @override
  Widget build(BuildContext context) {
    final say = _sayIn(context);
    final theme = Theme.of(context);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Text(row.trainerName.isEmpty ? say('مدرب', 'Coach') : row.trainerName,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 12),
            _SoldCount(row.packagesSold),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            DeskPill(say('جديدة: ${row.newPaidPackages}', 'New: ${row.newPaidPackages}'), color: AppColors.info),
            DeskPill(say('تجديدات: ${row.renewals}', 'Renewals: ${row.renewals}'), color: AppColors.info),
            // Nothing to say about trials for a coach who had none finish in the period.
            if (row.trialsFinished > 0)
              DeskPill(
                  say('اشتركوا بعد التجربة: ${row.trialsConverted} من ${row.trialsFinished}',
                      'Bought after trial: ${row.trialsConverted} of ${row.trialsFinished}'),
                  color: AppColors.success),
            DeskPill(say('حصص: ${row.sessionsLogged}', 'Sessions: ${row.sessionsLogged}'), color: AppColors.primary),
          ]),
        ],
      ),
    );
  }
}

/// Packages a coach sold, as the figure the eye lands on in the coach's card. Grey when the
/// coach sold nothing in the period, so the coaches who did sell stand out.
class _SoldCount extends StatelessWidget {
  final int count;
  const _SoldCount(this.count);

  @override
  Widget build(BuildContext context) {
    final say = _sayIn(context);
    final theme = Theme.of(context);
    final color = count > 0 ? AppColors.info : AppColors.grey500;
    return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Text('$count',
          key: const ValueKey('coach-packages-sold'),
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: color, height: 1)),
      const SizedBox(height: 2),
      Text(say('باقات اتباعت', 'Packages sold'), style: theme.textTheme.bodySmall?.copyWith(color: context.mutedText)),
    ]);
  }
}

/// Owner/manager summary card on the desk home (last 30 days).
class PtDashboardCard extends ConsumerWidget {
  const PtDashboardCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ar = _ar(context);
    return ref.watch(ptDashboardProvider(30)).when(
          // A reload that fails keeps the numbers that were there; the card used to vanish.
          skipError: true,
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
          error: (_, __) => DeskLoadFailed(
            ar ? 'تعذر تحميل أرقام آخر 30 يوم' : 'Could not load the last 30 days',
            onRetry: () => ref.invalidate(ptDashboardProvider(30)),
          ),
        );
  }
}
