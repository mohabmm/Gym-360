import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../home/presentation/providers/home_providers.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import '../providers/exercise_progress_providers.dart';
import '../providers/progress_providers.dart';

bool _ar(BuildContext c) => Localizations.localeOf(c).languageCode == 'ar';
String _t(BuildContext c, String ar, String en) => _ar(c) ? ar : en;

/// The biggest working-weight gain since the first session on any exercise.
({ExerciseHistoryModel exercise, double kg, int sessions})? biggestGain(ExerciseProgressModel board) {
  ({ExerciseHistoryModel exercise, double kg, int sessions})? best;
  for (final e in board.exercises) {
    final weighted = e.entries.where((x) => !x.isTimed && (x.weight ?? 0) > 0).toList();
    if (weighted.length < 2) continue;
    final gain = weighted.last.weight! - weighted.first.weight!;
    final beats = gain > (best?.kg ?? 0);
    if (beats) best = (exercise: e, kg: gain, sessions: weighted.length);
  }
  return best;
}

/// "My Progress → Overview": proof first (day N with the coach, the biggest win, totals, where
/// they're heading, milestones, this week), the pitch last.
class ProgressOverview extends ConsumerWidget {
  const ProgressOverview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(myExerciseProgressProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => AppErrorWidget(
            message: "Couldn't load your progress",
            messageAr: 'تعذر تحميل تقدمك',
            onRetry: () => ref.invalidate(myExerciseProgressProvider),
          ),
          data: (board) {
            final projection = StrengthProjection.of(board);
            return RefreshIndicator(
              onRefresh: () => ref.refresh(myExerciseProgressProvider.future),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _OverviewHero(board: board),
                  const SizedBox(height: 12),
                  _Totals(board: board),
                  if (projection != null) ...[const SizedBox(height: 12), _ProjectionCard(projection: projection)],
                  const SizedBox(height: 12),
                  _MilestonesPath(board: board),
                  _TopLifts(board: board),
                  const _BodySinceDayOne(),
                  const SizedBox(height: 12),
                  _ThisWeek(board: board),
                  const SizedBox(height: 12),
                  const TrialConversionCard(),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        );
  }
}

class _OverviewHero extends ConsumerWidget {
  final ExerciseProgressModel board;

  const _OverviewHero({required this.board});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final strings = ExerciseProgressStrings(_ar(context));
    final coach = ref.watch(myCoachNameProvider);
    final first = board.summary.firstSessionDate;
    final day = first == null ? null : DateTime.now().difference(first).inDays + 1;
    final gain = biggestGain(board);
    final goal = ref.watch(progressJourneyProvider).valueOrNull?.targetProgress;
    final title = day == null
        ? _t(context, 'رحلتك بدأت', 'Your journey starts here')
        : coach == null
            ? _t(context, 'اليوم $day', 'Day $day')
            : _t(context, 'اليوم $day مع كابتن $coach', 'Day $day with Coach $coach');
    final win = gain == null
        ? _t(context, 'مدربك بيسجل كل رقم. كل حصة هتبان هنا.',
            'Your coach records every number. Each session shows up here.')
        : _t(
            context,
            'بقيت أقوى: ${gain.exercise.displayName(true)} +${strings.kg(gain.kg)} في ${gain.sessions} حصص',
            "You're already stronger: ${gain.exercise.displayName(false)} +${strings.kg(gain.kg)} in ${gain.sessions} sessions",
          );
    return Container(
      key: const Key('overview_hero'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.secondary, borderRadius: BorderRadius.circular(24)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(win,
                    key: const Key('overview_win'), style: text.bodyMedium?.copyWith(color: const Color(0xFF6EE7A8))),
              ],
            ),
          ),
          if (goal != null) ...[
            const SizedBox(width: 12),
            SizedBox(
              width: 64,
              height: 64,
              child: Stack(alignment: Alignment.center, children: [
                CircularProgressIndicator(
                  value: goal.clamp(0.0, 1.0),
                  strokeWidth: 7,
                  backgroundColor: Colors.white12,
                  valueColor: const AlwaysStoppedAnimation(AppColors.accentGold),
                ),
                Text('${(goal.clamp(0.0, 1.0) * 100).round()}%',
                    style: text.labelLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  final ExerciseProgressModel board;

  const _Totals({required this.board});

  @override
  Widget build(BuildContext context) {
    final totals = Milestone.totalsOf(board);
    final records = board.exercises.expand((e) => e.entries).where((e) => e.isPersonalBest).length;
    Widget tile(String label, String value, Key key) => Expanded(
          child: AppCard(
            margin: const EdgeInsetsDirectional.only(end: 8),
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value,
                  key: key, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
              Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.grey600)),
            ]),
          ),
        );
    return Row(children: [
      tile(_t(context, 'حصص', 'Sessions'), '${totals.sessions}', const Key('overview_sessions')),
      tile(_t(context, 'طن رفعته', 'Tonnes lifted'), totals.tonnes.toStringAsFixed(1), const Key('overview_tonnes')),
      tile(_t(context, 'أرقام قياسية', 'Records'), '$records', const Key('overview_records')),
    ]);
  }
}

class _ProjectionCard extends StatelessWidget {
  final StrengthProjection projection;

  const _ProjectionCard({required this.projection});

  @override
  Widget build(BuildContext context) {
    final isArabic = _ar(context);
    final text = Theme.of(context).textTheme;
    final strings = ExerciseProgressStrings(isArabic);
    final start = projection.actual.first.date;
    double x(DateTime d) => d.difference(start).inDays.toDouble();
    final actual = [for (final p in projection.actual) FlSpot(x(p.date), p.kg)];
    final last = projection.actual.last;
    final estimate = [FlSpot(x(last.date), last.kg), FlSpot(x(projection.targetDate), projection.targetKg)];
    final name = projection.exercise.displayName(isArabic);
    final when = DateFormat(isArabic ? 'MMMM' : 'MMMM', isArabic ? 'ar' : 'en').format(projection.targetDate);
    return AppCard(
      key: const Key('overview_projection'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_t(context, 'رايح على فين', "Where you're heading"),
              style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            _t(context, '$name حوالي ${strings.kg(projection.targetKg)} بحلول $when',
                '$name about ${strings.kg(projection.targetKg)} by $when'),
            style: text.bodyMedium,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 140,
            child: LineChart(LineChartData(
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: const FlTitlesData(show: false),
              lineTouchData: const LineTouchData(enabled: false),
              lineBarsData: [
                LineChartBarData(
                    spots: actual, color: AppColors.primary, barWidth: 3, dotData: const FlDotData(show: true)),
                LineChartBarData(
                  spots: estimate,
                  color: AppColors.accentGold,
                  barWidth: 3,
                  dashArray: const [6, 4],
                  dotData: const FlDotData(show: true),
                ),
              ],
            )),
          ),
          const SizedBox(height: 6),
          Text(
            _t(context, 'تقدير من أرقام حصصك لو كملت بنفس المعدل، مش وعد.',
                'An estimate from your sessions if you keep the same pace — not a promise.'),
            style: text.labelSmall?.copyWith(color: AppColors.grey500),
          ),
        ],
      ),
    );
  }
}

/// Sessions milestones as a path: reached, next, locked.
class _MilestonesPath extends StatelessWidget {
  final ExerciseProgressModel board;

  const _MilestonesPath({required this.board});

  @override
  Widget build(BuildContext context) {
    final done = board.sessions.length;
    final steps = Milestone.sessionSteps;
    final nextIndex = steps.indexWhere((s) => s > done);
    final from = (nextIndex < 0 ? steps.length - 1 : nextIndex) - 1;
    final shown = steps.sublist(from.clamp(0, steps.length - 1), (from + 4).clamp(0, steps.length));
    final text = Theme.of(context).textTheme;
    return AppCard(
      key: const Key('overview_milestones'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_t(context, 'محطاتك', 'Your milestones'), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Row(children: [
            for (final s in shown)
              Expanded(
                child: Column(children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: s <= done
                        ? AppColors.success
                        : (s == steps[nextIndex < 0 ? 0 : nextIndex] ? AppColors.primary : AppColors.grey100),
                    child: Icon(
                      s <= done
                          ? Icons.check
                          : (s == steps[nextIndex < 0 ? 0 : nextIndex] ? Icons.flag : Icons.lock_outline),
                      size: 18,
                      color: s <= done || s == steps[nextIndex < 0 ? 0 : nextIndex] ? Colors.white : AppColors.grey500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(_t(context, '$s حصة', s == 1 ? '1 session' : '$s sessions'),
                      style: text.labelSmall, textAlign: TextAlign.center),
                ]),
              ),
          ]),
        ],
      ),
    );
  }
}

/// Mon–Sun: days trained (logged sessions) and booked (upcoming).
class _ThisWeek extends ConsumerWidget {
  final ExerciseProgressModel board;

  const _ThisWeek({required this.board});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    final upcoming = ref.watch(upcomingSessionsProvider).valueOrNull ?? const <SessionModel>[];
    final text = Theme.of(context).textTheme;
    const daysEn = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const daysAr = ['إثن', 'ثلا', 'أرب', 'خمي', 'جمع', 'سبت', 'أحد'];
    return AppCard(
      key: const Key('overview_week'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_t(context, 'الأسبوع ده', 'This week'), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Row(children: [
            for (var i = 0; i < 7; i++)
              Builder(builder: (context) {
                final day = monday.add(Duration(days: i));
                final trained = board.sessions.any((s) => sameDay(s.date, day));
                final booked = !trained &&
                    upcoming.any((s) => sameDay(s.scheduledAt, day) && !s.status.toLowerCase().contains('cancel'));
                return Expanded(
                  child: Column(children: [
                    Text(_ar(context) ? daysAr[i] : daysEn[i],
                        style: text.labelSmall?.copyWith(color: AppColors.grey500)),
                    const SizedBox(height: 4),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: trained ? AppColors.success : Colors.transparent,
                        border:
                            Border.all(color: booked ? AppColors.primary : AppColors.grey300, width: booked ? 2 : 1),
                      ),
                      child: trained ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                    ),
                  ]),
                );
              }),
          ]),
        ],
      ),
    );
  }
}

/// "Top lifts": up to four exercises the coach logged most, best now vs the first time.
class _TopLifts extends StatelessWidget {
  final ExerciseProgressModel board;

  const _TopLifts({required this.board});

  @override
  Widget build(BuildContext context) {
    final strings = ExerciseProgressStrings(_ar(context));
    final text = Theme.of(context).textTheme;
    final lifts = board.exercises.where((e) => e.entries.isNotEmpty).toList()
      ..sort((a, b) => b.entries.length.compareTo(a.entries.length));
    final top = lifts.take(4).toList();
    if (top.isEmpty) return const SizedBox.shrink();

    String value(ExerciseEntryModel e) =>
        e.isTimed ? '${e.bestSeconds ?? 0} ${_t(context, 'ث', 's')}' : strings.kg(e.weight);
    ({String label, Color color}) change(ExerciseHistoryModel ex) {
      final timed = ex.entries.last.isTimed;
      final same = ex.entries.where((e) => e.isTimed == timed).toList();
      if (same.length < 2) return (label: _t(context, 'أول مرة', 'First time'), color: AppColors.info);
      double metric(ExerciseEntryModel e) => (timed ? e.bestSeconds?.toDouble() : e.weight) ?? 0;
      final d = metric(same.last) - metric(same.first);
      if (d == 0) return (label: _t(context, 'زي ما هو', 'Same'), color: AppColors.grey600);
      final amount = timed ? '${d.abs().round()} ${_t(context, 'ث', 's')}' : strings.kg(d.abs());
      return (label: '${d > 0 ? '▲' : '▼'} $amount', color: d > 0 ? AppColors.success : AppColors.warning);
    }

    return Padding(
      key: const Key('overview_top_lifts'),
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_t(context, 'أقوى تمارينك', 'Top lifts'), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.9,
          children: [
            for (final ex in top)
              AppCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(ex.displayName(strings.isArabic),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelMedium?.copyWith(color: AppColors.grey600, fontWeight: FontWeight.w600)),
                      Text(value(ex.entries.last), style: text.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                      Builder(builder: (_) {
                        final c = change(ex);
                        return Text(c.label,
                            style: text.labelSmall?.copyWith(color: c.color, fontWeight: FontWeight.w700));
                      }),
                    ]),
              ),
          ],
        ),
      ]),
    );
  }
}

/// "Body since day one": weight, waist and body fat from the coach's first check-in to now.
class _BodySinceDayOne extends ConsumerWidget {
  const _BodySinceDayOne();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journey = ref.watch(progressJourneyProvider).valueOrNull;
    if (journey == null) return const SizedBox.shrink();
    final strings = ProgressJourneyStrings(_ar(context));
    final text = Theme.of(context).textTheme;
    final changes = [ProgressMetric.weight, ProgressMetric.waist, ProgressMetric.bodyFat]
        .map(journey.change)
        .whereType<MetricChange>()
        .where((c) => c.first != c.latest)
        .toList();
    if (changes.isEmpty) return const SizedBox.shrink();
    String unit(String u) => u == '%' ? '%' : ' $u';
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        key: const Key('overview_body'),
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(_t(context, 'جسمك من أول يوم', 'Body since day one'),
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ),
            Text(_t(context, 'قياسات مدربك', 'Measured by your coach'),
                style: text.labelSmall?.copyWith(color: AppColors.grey600)),
          ]),
          for (final c in changes)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [
                Expanded(
                    child:
                        Text(strings.metric(c.metric), style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
                Text('${c.first.compact} → ', style: text.bodySmall?.copyWith(color: AppColors.grey600)),
                Text('${c.latest.compact}${unit(c.unit)}',
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (c.tone == ChangeTone.good ? AppColors.success : AppColors.grey500).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('${c.delta > 0 ? '+' : '−'}${c.delta.abs().compact}',
                      style: text.labelSmall?.copyWith(
                          color: c.tone == ChangeTone.good ? AppColors.success : AppColors.grey600,
                          fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
