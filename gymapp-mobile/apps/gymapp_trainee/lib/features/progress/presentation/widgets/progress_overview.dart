import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/load_failed.dart';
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
          skipError: ref.watch(keepLastDataProvider),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => LoadFailed(
            message: "Couldn't load your progress",
            messageAr: 'ماقدرناش نحمّل تقدمك',
            onRetry: () => ref.invalidate(myExerciseProgressProvider),
          ),
          data: (board) {
            final projection = StrengthProjection.of(board, now: DateTime.now());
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
                  if (flags.isEnabled(FeatureFlagKeys.ptStrengthWins)) LatestCoachNoteCard(board: board),
                  if (flags.isEnabled(FeatureFlagKeys.ptGoalRoadmap) && journey != null)
                    GoalRoadmapCard(onEditGoal: () => editMyGoal(context, ref, journey)),
                  OverviewTotals(board: board, attendedSessions: attended),
                  if (projection != null) ...[const SizedBox(height: 12), _ProjectionCard(projection: projection)],
                  const SizedBox(height: 12),
                  _MilestonesPath(done: attended > board.sessions.length ? attended : board.sessions.length),
                  _TopLifts(board: board),
                  const _BodySinceDayOne(),
                  const SizedBox(height: 12),
                  _ThisWeek(board: board),
                  const SizedBox(height: 12),
                  if (flags.isEnabled(FeatureFlagKeys.ptSuccessStories)) const PeopleLikeYouSection(),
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
    final startedWith = board.sessions.isEmpty ? coach : ref.watch(coachOfSessionProvider(board.sessions.first.sessionId));
    final title = switch ((day, coach)) {
      (null, _) => _t(context, 'رحلتك بدأت', 'Your journey starts here'),
      (_, null) => _t(context, 'اليوم $day', 'Day $day'),
      _ when startedWith != coach => _t(context, 'اليوم $day · دلوقتي مع كابتن $coach', 'Day $day · now with Coach $coach'),
      _ => _t(context, 'اليوم $day مع كابتن $coach', 'Day $day with Coach $coach'),
    };
    final win = gain == null
        ? _t(context, 'مدربك بيسجل كل رقم. كل حصة هتبان هنا.',
            'Your coach records every number. Each session shows up here.')
        : _t(
            context,
            'بقيت أقوى: ${gain.exercise.displayName(true)} +${strings.kg(gain.kg)} في ${sessionsAr(gain.sessions)}',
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
                        : (s == steps[nextIndex < 0 ? 0 : nextIndex] ? AppColors.primary : context.trackFill),
                    child: Icon(
                      s <= done
                          ? Icons.check
                          : (s == steps[nextIndex < 0 ? 0 : nextIndex] ? Icons.flag : Icons.lock_outline),
                      size: 18,
                      color: s <= done || s == steps[nextIndex < 0 ? 0 : nextIndex] ? Colors.white : AppColors.grey500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(_t(context, sessionsAr(s), s == 1 ? '1 session' : '$s sessions'),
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
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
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
                final trained = trainedOn.any((date) => sameDay(date, day));
                final booked = !trained &&
                    upcoming.any((s) => sameDay(s.scheduledAt, day) && !s.status.toLowerCase().contains('cancel'));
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

    double? metric(ExerciseEntryModel e) => e.isTimed ? e.bestSeconds?.toDouble() : e.weight;
    // A time the coach wrote no weight is no number, not a fall to zero.
    ExerciseEntryModel shown(ExerciseHistoryModel ex) =>
        ex.entries.lastWhere((e) => metric(e) != null, orElse: () => ex.entries.last);
    String value(ExerciseHistoryModel ex) {
      final e = shown(ex);
      return e.isTimed ? '${e.bestSeconds ?? 0} ${_t(context, 'ث', 's')}' : strings.kg(e.weight);
    }

    ({String label, Color color}) change(ExerciseHistoryModel ex) {
      final timed = shown(ex).isTimed;
      final same = ex.entries.where((e) => e.isTimed == timed && metric(e) != null).toList();
      if (same.length < 2) return (label: _t(context, 'أول مرة', 'First time'), color: AppColors.info);
      final d = metric(same.last)! - metric(same.first)!;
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
        for (var i = 0; i < top.length; i += 2)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            // Two tiles a row, as tall as their text needs: a fixed tile height cut the numbers
            // off on small phones with large text.
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _liftTile(context, top[i], value(top[i]), change(top[i]))),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < top.length
                      ? _liftTile(context, top[i + 1], value(top[i + 1]), change(top[i + 1]))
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

/// "Body since day one": weight, waist and body fat from the first check-in to now.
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
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        key: const Key('overview_body'),
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Side by side, or one under the other with big letters.
          Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(_t(context, 'جسمك من أول يوم', 'Body since day one'),
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            if (journey.fromDayOne.every((e) => ProgressJourney.measuredBy(e) == MeasuredBy.coach))
              Text(_t(context, 'قياسات مدربك', 'Measured by your coach'),
                  style: text.labelSmall?.copyWith(color: context.mutedText)),
          ]),
          for (final c in changes)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [
                Expanded(
                    flex: 2,
                    child:
                        Text(strings.metric(c.metric), style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
                // The numbers stay on one line, a little smaller where big letters leave no room.
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FittedBox(fit: BoxFit.scaleDown, child: _Change(change: c, strings: strings)),
                  ),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// "92 ← 90 كجم" and how much that is, in green when it is the way the member wants to go.
class _Change extends StatelessWidget {
  final MetricChange change;
  final ProgressJourneyStrings strings;

  const _Change({required this.change, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final good = change.tone == ChangeTone.good;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text('${change.first.compact} ${_t(context, '←', '→')} ', style: text.bodySmall?.copyWith(color: context.mutedText)),
      Text(strings.value(change.latestValue), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(width: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: (good ? AppColors.success : AppColors.grey500).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        // A signed number reads left to right in Arabic too: "+2.5", never "2.5+".
        child: Text('${change.delta > 0 ? '+' : '−'}${change.delta.abs().compact}',
            key: Key('overview_change_${change.metric.name}'),
            textDirection: TextDirection.ltr,
            style: text.labelSmall?.copyWith(color: good ? AppColors.success : AppColors.grey600, fontWeight: FontWeight.w700)),
      ),
    ]);
  }
}
