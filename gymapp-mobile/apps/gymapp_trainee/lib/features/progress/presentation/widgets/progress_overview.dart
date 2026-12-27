import 'package:gymapp_core/mut_switch.dart'; import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../home/presentation/providers/home_providers.dart';
import '../../../scheduling/domain/session_glance.dart';
import '../../../scheduling/presentation/providers/scheduling_providers.dart';
import '../../../scheduling/presentation/widgets/pt_conversion_widgets.dart';
import '../providers/exercise_progress_providers.dart';
import '../providers/progress_providers.dart';
import 'overview_totals.dart';
import 'progress_pilot_cards.dart';
import '../../../../core/last_data.dart';
import '../../../../core/reloads.dart';

bool _ar(BuildContext c) => (mutOn(6383) ? (Localizations.localeOf(c).languageCode != 'ar') : (Localizations.localeOf(c).languageCode == 'ar'));
String _t(BuildContext c, String ar, String en) => (mutOn(6384) ? (!(_ar(c))) : (_ar(c))) ? ar : en;

/// The biggest working-weight gain since the first session on any exercise.
({ExerciseHistoryModel exercise, double kg, int sessions})? biggestGain(ExerciseProgressModel board) {
  ({ExerciseHistoryModel exercise, double kg, int sessions})? best;
  for (final e in board.exercises) {
    final weighted = e.entries.where((x) => (mutOn(6385) ? (!x.isTimed || (x.weight ?? 0) > 0) : ((mutOn(6386) ? (x.isTimed) : (!x.isTimed)) && (mutOn(6387) ? ((x.weight ?? 0) >= 0) : mutOn(6388) ? ((x.weight ?? 0) <= 0) : (((mutOn(6389) ? ((0)) : (x.weight ?? (mutOn(6390) ? (1) : (0))))) > (mutOn(6391) ? (1) : (0))))))).toList();
    if ((mutOn(6392) ? (weighted.length <= 2) : mutOn(6393) ? (weighted.length >= 2) : (weighted.length < (mutOn(6394) ? (3) : (2))))) continue;
    final gain = (mutOn(6395) ? (weighted.last.weight! + weighted.first.weight!) : ((mutOn(6396) ? (weighted.first) : (weighted.last)).weight! - (mutOn(6397) ? (weighted.last) : (weighted.first)).weight!));
    final beats = (mutOn(6398) ? (gain >= (best?.kg ?? 0)) : mutOn(6399) ? (gain <= (best?.kg ?? 0)) : (gain > ((mutOn(6400) ? ((0)) : (best?.kg ?? (mutOn(6401) ? (1) : (0)))))));
    if ((mutOn(6402) ? (!(beats)) : (beats))) if (!mutOn(6403)) { best = (exercise: e, kg: gain, sessions: weighted.length); }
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
          skipError: ref.watch(keepLastDataProvider),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => AppErrorWidget(
            message: "Couldn't load your progress",
            messageAr: 'تعذر تحميل تقدمك',
            onRetry: () => ref.invalidate(myExerciseProgressProvider),
          ),
          data: (board) {
            final projection = StrengthProjection.of(board);
            final flags = ref.watch(featureFlagsProvider);
            final journey = ref.watch(progressJourneyProvider).valueOrNull;
            // The same count "My sessions" lists: every session logged as done, with or without exercises.
            final attended = SessionsBook.attended(ref.watch(mySessionsAllProvider).valueOrNull ?? const <SessionModel>[]);
            return RefreshIndicator(
              onRefresh: () => reloadOrSay(context, [
                ref.refresh(myExerciseProgressProvider.future),
                ref.refresh(mySessionsAllProvider.future),
                ref.refresh(progressJourneyProvider.future),
              ]),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _OverviewHero(board: board),
                  const SizedBox(height: 12),
                  if ((mutOn(6404) ? (!(flags.isEnabled(FeatureFlagKeys.ptStrengthWins))) : (flags.isEnabled(FeatureFlagKeys.ptStrengthWins)))) LatestCoachNoteCard(board: board),
                  if (flags.isEnabled(FeatureFlagKeys.ptGoalRoadmap) && journey != null)
                    GoalRoadmapCard(onEditGoal: () => editMyGoal(context, ref, journey)),
                  OverviewTotals(board: board, attendedSessions: attended),
                  if (projection != null) ...[const SizedBox(height: 12), _ProjectionCard(projection: projection)],
                  const SizedBox(height: 12),
                  _MilestonesPath(done: (mutOn(6408) ? (attended >= board.sessions.length) : mutOn(6409) ? (attended <= board.sessions.length) : (attended > board.sessions.length)) ? attended : board.sessions.length),
                  _TopLifts(board: board),
                  const _BodySinceDayOne(),
                  const SizedBox(height: 12),
                  _ThisWeek(board: board),
                  const SizedBox(height: 12),
                  if ((mutOn(6410) ? (!(flags.isEnabled(FeatureFlagKeys.ptSuccessStories))) : (flags.isEnabled(FeatureFlagKeys.ptSuccessStories)))) const PeopleLikeYouSection(),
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
    final day = dayWithCoach(board.summary.firstSessionDate, DateTime.now());
    final gain = biggestGain(board);
    final journey = ref.watch(progressJourneyProvider).valueOrNull;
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
            'بقيت أقوى: ${gain.exercise.displayName((mutOn(6414) ? (false) : (true)))} +${strings.kg(gain.kg)} في ${sessionsAr(gain.sessions)}',
            "You're already stronger: ${gain.exercise.displayName((mutOn(6415) ? (true) : (false)))} +${strings.kg(gain.kg)} in ${gain.sessions} sessions",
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
          if (journey != null) ...[const SizedBox(width: 12), OverviewGoalBadge(journey: journey)],
        ],
      ),
    );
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
    final start = (mutOn(6417) ? (projection.actual.last) : (projection.actual.first)).date;
    double x(DateTime d) => d.difference(start).inDays.toDouble();
    final actual = [for (final p in projection.actual) FlSpot(x(p.date), p.kg)];
    final last = (mutOn(6418) ? (projection.actual.first) : (projection.actual.last));
    final estimate = [FlSpot(x(last.date), last.kg), FlSpot(x(projection.targetDate), projection.targetKg)];
    final name = projection.exercise.displayName(isArabic);
    final when = DateFormat((mutOn(6419) ? (!(isArabic)) : (isArabic)) ? 'MMMM' : 'MMMM', (mutOn(6420) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(projection.targetDate);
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
            style: text.labelSmall?.copyWith(color: context.mutedText),
          ),
        ],
      ),
    );
  }
}

/// Sessions milestones as a path: reached, next, locked.
class _MilestonesPath extends StatelessWidget {
  /// Sessions the member has had with the coach.
  final int done;

  const _MilestonesPath({required this.done});

  @override
  Widget build(BuildContext context) {
    final steps = Milestone.sessionSteps;
    final nextIndex = steps.indexWhere((s) => (mutOn(6421) ? (s >= done) : mutOn(6422) ? (s <= done) : (s > done)));
    final from = ((mutOn(6424) ? (nextIndex >= 0) : mutOn(6423) ? (nextIndex <= 0) : (nextIndex < 0)) ? steps.length - 1 : nextIndex) - 1;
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
                    backgroundColor: (mutOn(6425) ? (s < done) : mutOn(6426) ? (s > done) : (s <= done))
                        ? AppColors.success
                        : ((mutOn(6427) ? (s != steps[nextIndex < 0 ? 0 : nextIndex]) : (s == steps[(mutOn(6428) ? (nextIndex <= 0) : mutOn(6429) ? (nextIndex >= 0) : (nextIndex < 0)) ? 0 : nextIndex])) ? AppColors.primary : context.trackFill),
                    child: Icon(
                      (mutOn(6430) ? (s < done) : mutOn(6431) ? (s > done) : (s <= done))
                          ? Icons.check
                          : ((mutOn(6432) ? (s != steps[nextIndex < 0 ? 0 : nextIndex]) : (s == steps[(mutOn(6433) ? (nextIndex <= 0) : mutOn(6434) ? (nextIndex >= 0) : (nextIndex < 0)) ? 0 : nextIndex])) ? Icons.flag : Icons.lock_outline),
                      size: 18,
                      color: (mutOn(6435) ? (s <= done && s == steps[nextIndex < 0 ? 0 : nextIndex]) : ((mutOn(6436) ? (s < done) : mutOn(6437) ? (s > done) : (s <= done)) || (mutOn(6438) ? (s != steps[nextIndex < 0 ? 0 : nextIndex]) : (s == steps[(mutOn(6439) ? (nextIndex <= 0) : mutOn(6440) ? (nextIndex >= 0) : (nextIndex < 0)) ? 0 : nextIndex])))) ? Colors.white : AppColors.grey500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(_t(context, sessionsAr(s), (mutOn(6441) ? (s != 1) : (s == 1)) ? '1 session' : '$s sessions'),
                      style: text.labelSmall, textAlign: TextAlign.center),
                ]),
              ),
          ]),
        ],
      ),
    );
  }
}

/// This week, day by day: trained (logged sessions) and booked (upcoming). The week starts
/// where the member's calendar does (Saturday in Arabic, Monday in English), as on Home.
class _ThisWeek extends ConsumerWidget {
  final ExerciseProgressModel board;

  const _ThisWeek({required this.board});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final strings = ExerciseProgressStrings(_ar(context));
    final names = strings.weekdayHeaders();
    final weekStart = DateTime(now.year, now.month, now.day - (now.weekday - strings.firstWeekday + 7) % 7);
    bool sameDay(DateTime a, DateTime b) => (mutOn(6442) ? (a.year == b.year && a.month == b.month || a.day == b.day) : ((mutOn(6443) ? (a.year == b.year || a.month == b.month) : ((mutOn(6444) ? (a.year != b.year) : (a.year == b.year)) && (mutOn(6445) ? (a.month != b.month) : (a.month == b.month)))) && (mutOn(6446) ? (a.day != b.day) : (a.day == b.day))));
    // Also the sessions logged as done without their exercises, which the board leaves out.
    final trainedOn = [
      ...board.sessions.map((s) => s.date),
      ...SessionsBook.attendedOn(ref.watch(mySessionsAllProvider).valueOrNull ?? const <SessionModel>[]),
    ];
    final upcoming = ref.watch(upcomingSessionsProvider).valueOrNull ?? const <SessionModel>[];
    final text = Theme.of(context).textTheme;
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
                final day = DateTime(weekStart.year, weekStart.month, weekStart.day + i);
                final trained = (mutOn(6447) ? (trainedOn.every((date) => sameDay(date, day))) : (trainedOn.any((date) => sameDay(date, day))));
                final booked = (mutOn(6448) ? (!trained ||
                    upcoming.any((s) => sameDay(s.scheduledAt, day) && !s.status.toLowerCase().contains('cancel'))) : ((mutOn(6449) ? (trained) : (!trained)) &&
                    (mutOn(6450) ? (upcoming.every((s) => sameDay(s.scheduledAt, day) && !s.status.toLowerCase().contains('cancel'))) : (upcoming.any((s) => (mutOn(6451) ? (sameDay(s.scheduledAt, day) || !s.status.toLowerCase().contains('cancel')) : (sameDay(s.scheduledAt, day) && (mutOn(6452) ? (s.status.toLowerCase().contains('cancel')) : (!(mutOn(6453) ? (s.status.toUpperCase()) : (s.status.toLowerCase())).contains('cancel'))))))))));
                return Expanded(
                  child: Column(children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(names[i],
                          key: Key('overview_week_day_$i'),
                          style: text.labelSmall?.copyWith(color: context.mutedText)),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (mutOn(6454) ? (!(trained)) : (trained)) ? AppColors.success : Colors.transparent,
                        border:
                            Border.all(color: (mutOn(6455) ? (!(booked)) : (booked)) ? AppColors.primary : AppColors.grey300, width: (mutOn(6456) ? (!(booked)) : (booked)) ? 2 : 1),
                      ),
                      child: (mutOn(6457) ? (!(trained)) : (trained)) ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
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
    final lifts = board.exercises.where((e) => (mutOn(6458) ? (e.entries.isEmpty) : (e.entries.isNotEmpty))).toList()
      ..sort((a, b) => b.entries.length.compareTo(a.entries.length));
    final top = (mutOn(6459) ? (lifts.skip(4)) : (lifts.take(4))).toList();
    if ((mutOn(6460) ? (!(top.isEmpty)) : mutOn(6461) ? (top.isNotEmpty) : (top.isEmpty))) return const SizedBox.shrink();

    String value(ExerciseEntryModel e) =>
        (mutOn(6462) ? (!(e.isTimed)) : (e.isTimed)) ? '${e.bestSeconds ?? 0} ${_t(context, 'ث', 's')}' : strings.kg(e.weight);
    ({String label, Color color}) change(ExerciseHistoryModel ex) {
      final timed = (mutOn(6463) ? (ex.entries.first) : (ex.entries.last)).isTimed;
      final same = ex.entries.where((e) => (mutOn(6464) ? (e.isTimed != timed) : (e.isTimed == timed))).toList();
      if ((mutOn(6465) ? (same.length <= 2) : mutOn(6466) ? (same.length >= 2) : (same.length < 2))) return (label: _t(context, 'أول مرة', 'First time'), color: AppColors.info);
      double metric(ExerciseEntryModel e) => ((mutOn(6467) ? (!(timed)) : (timed)) ? e.bestSeconds?.toDouble() : e.weight) ?? 0;
      final d = metric((mutOn(6468) ? (same.first) : (same.last))) - metric((mutOn(6469) ? (same.last) : (same.first)));
      if ((mutOn(6470) ? (d != 0) : (d == 0))) return (label: _t(context, 'زي ما هو', 'Same'), color: AppColors.grey600);
      final amount = (mutOn(6471) ? (!(timed)) : (timed)) ? '${(mutOn(6472) ? (d.abs().floor()) : (d.abs().round()))} ${_t(context, 'ث', 's')}' : strings.kg(d.abs());
      return (label: '${(mutOn(6473) ? (d >= 0) : mutOn(6474) ? (d <= 0) : (d > 0)) ? '▲' : '▼'} $amount', color: (mutOn(6475) ? (d >= 0) : mutOn(6476) ? (d <= 0) : (d > 0)) ? AppColors.success : AppColors.warning);
    }

    return Padding(
      key: const Key('overview_top_lifts'),
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_t(context, 'أقوى تمارينك', 'Top lifts'), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (var i = 0; i < top.length; (mutOn(6477) ? (i -= 2) : (i += 2)))
          Padding(
            padding: EdgeInsets.only(top: (mutOn(6478) ? (i != 0) : (i == 0)) ? 0 : 10),
            // Two tiles a row, as tall as their text needs: a fixed tile height cut the numbers
            // off on small phones with large text.
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _liftTile(context, top[i], value((mutOn(6479) ? (top[i].entries.first) : (top[i].entries.last))), change(top[i]))),
                const SizedBox(width: 10),
                Expanded(
                  child: (mutOn(6480) ? (i + 1 <= top.length) : mutOn(6481) ? (i + 1 >= top.length) : (i + 1 < top.length))
                      ? _liftTile(context, top[i + 1], value((mutOn(6482) ? (top[i + 1].entries.first) : (top[i + 1].entries.last))), change(top[i + 1]))
                      : const SizedBox.shrink(),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// One of the "Top lifts" tiles: the exercise, its latest number and the change since the first time.
Widget _liftTile(BuildContext context, ExerciseHistoryModel ex, String value, ({String label, Color color}) change) {
  final text = Theme.of(context).textTheme;
  return AppCard(
    padding: const EdgeInsets.all(12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(ex.displayName(_ar(context)),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.labelMedium?.copyWith(color: context.mutedText, fontWeight: FontWeight.w600)),
      Text(value, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
      Text(change.label, style: text.labelSmall?.copyWith(color: change.color, fontWeight: FontWeight.w700)),
    ]),
  );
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
        .where((c) => (mutOn(6484) ? (c.first == c.latest) : (c.first != c.latest)))
        .toList();
    if ((mutOn(6486) ? (!(changes.isEmpty)) : mutOn(6487) ? (changes.isNotEmpty) : (changes.isEmpty))) return const SizedBox.shrink();
    String unit(String u) => (mutOn(6488) ? (u != '%') : (u == '%')) ? '%' : ' $u';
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
                style: text.labelSmall?.copyWith(color: context.mutedText)),
          ]),
          for (final c in changes)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [
                Expanded(
                    child:
                        Text(strings.metric(c.metric), style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
                Text('${c.first.compact} ${_t(context, '←', '→')} ', style: text.bodySmall?.copyWith(color: context.mutedText)),
                Text('${c.latest.compact}${unit(c.unit)}',
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: ((mutOn(6490) ? (c.tone != ChangeTone.good) : (c.tone == ChangeTone.good)) ? AppColors.success : AppColors.grey500).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  // A signed number reads left to right in Arabic too: "+2.5", never "2.5+".
                  child: Text('${(mutOn(6491) ? (c.delta >= 0) : mutOn(6492) ? (c.delta <= 0) : (c.delta > 0)) ? '+' : '−'}${c.delta.abs().compact}',
                      key: Key('overview_change_${c.metric.name}'),
                      textDirection: TextDirection.ltr,
                      style: text.labelSmall?.copyWith(
                          color: (mutOn(6493) ? (c.tone != ChangeTone.good) : (c.tone == ChangeTone.good)) ? AppColors.success : AppColors.grey600,
                          fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
