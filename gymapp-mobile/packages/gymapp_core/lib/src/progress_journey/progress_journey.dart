import '../models/body_metric_model.dart';
import '../utils/extensions.dart';
import 'progress_journey_model.dart';
import 'progress_metric.dart';

/// Change of one metric between day one and now.
class MetricChange {
  final ProgressMetric metric;
  final double first;
  final double latest;
  final String unit;
  final ChangeTone tone;

  const MetricChange({
    required this.metric,
    required this.first,
    required this.latest,
    required this.unit,
    required this.tone,
  });

  double get delta => latest - first;

  MetricValue get firstValue => MetricValue(first, unit);
  MetricValue get latestValue => MetricValue(latest, unit);
  MetricValue get deltaValue => MetricValue(delta, unit);
}

/// How far the member is from day one to their target weight.
class WayToTarget {
  /// 0 to 1 of the way done.
  final double share;
  final MetricValue target;
  final MetricValue left;

  const WayToTarget({required this.share, required this.target, required this.left});

  bool get isDone => share >= 1;

  /// Whole percents, never 100 before the end. 3.6 of 12 kilos is 29.999…% to a computer and 30 to
  /// everybody else.
  int get percent => (share * 100 + 1e-6).floor();
}

/// One point on a metric's chart.
class MetricPoint {
  final DateTime date;
  final double value;
  final bool coachMeasured;

  const MetricPoint({required this.date, required this.value, required this.coachMeasured});
}

/// One check-in in the timeline, with what changed since the previous one.
class CheckIn {
  final BodyMetricEntryModel entry;
  final DateTime date;
  final List<MetricChange> changes;
  final bool isDayOne;

  const CheckIn({required this.entry, required this.date, required this.changes, required this.isDayOne});
}

/// One metric of a check-in, compared with the reading before it and with day one.
class CheckInReading {
  final ProgressMetric metric;
  final MetricValue value;
  final MetricChange? sincePrevious;
  final MetricChange? sinceDayOne;

  const CheckInReading({required this.metric, required this.value, this.sincePrevious, this.sinceDayOne});
}

/// Who measured an entry.
enum MeasuredBy { coach, member, inBody }

/// pt.progress_measurements: the member's progress from day one, derived from all entries.
///
/// Day one is the coach's first measurement; with no coach entry yet it's the earliest entry
/// ([baselineIsSelfReported]). Each metric's change uses the latest entry that has it.
class ProgressJourney {
  /// All entries, oldest first.
  final List<BodyMetricEntryModel> entries;
  final BodyMetricEntryModel? baseline;
  final bool baselineIsSelfReported;
  final ProgressGoalModel? goal;

  const ProgressJourney._(this.entries, this.baseline, this.baselineIsSelfReported, this.goal);

  factory ProgressJourney.from(ProgressJourneyModel model) {
    final sorted = [...model.entries]..sort(_byDate);
    final coachFirst = sorted.where((e) => measuredBy(e) == MeasuredBy.coach).firstOrNull;
    final baseline = coachFirst ?? sorted.firstOrNull;
    return ProgressJourney._(sorted, baseline, coachFirst == null && baseline != null, model.goal);
  }

  static int _byDate(BodyMetricEntryModel a, BodyMetricEntryModel b) {
    final byDay = dateOf(a).compareTo(dateOf(b));
    return byDay != 0 ? byDay : a.createdAt.compareTo(b.createdAt);
  }

  static DateTime dateOf(BodyMetricEntryModel e) => DateTime.tryParse(e.date) ?? e.createdAt;

  static MeasuredBy measuredBy(BodyMetricEntryModel e) => switch (e.source.toLowerCase()) {
        'trainermeasured' => MeasuredBy.coach,
        'inbodyscan' => MeasuredBy.inBody,
        _ => MeasuredBy.member,
      };

  ProgressGoalType? get goalType => goal?.goal;
  bool get isEmpty => baseline == null;

  /// The coach measures at the member's first check-in only (and may redo it that day); the
  /// member logs the next ones. What the member logged alone before does not count. Mirrors the server rule (Progress.CoachMeasurement.Forbidden).
  bool coachMayMeasure(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return entries.where((e) => measuredBy(e) == MeasuredBy.coach).every((e) {
      final d = dateOf(e);
      return !DateTime(d.year, d.month, d.day).isBefore(today);
    });
  }

  /// Entries from day one on (earlier self-logged entries are kept in the timeline only).
  List<BodyMetricEntryModel> get fromDayOne {
    final start = baseline;
    if (start == null) return const [];
    return entries.skipWhile((e) => !identical(e, start)).toList();
  }

  /// True while day one is the only check-in.
  bool get hasOnlyBaseline => fromDayOne.length == 1;

  BodyMetricEntryModel? get latest => entries.lastOrNull;

  DateTime? get startDate => baseline == null ? null : dateOf(baseline!);

  int daysSinceStart(DateTime now) {
    final start = startDate;
    if (start == null) return 0;
    return now.calendarDaysSince(start).clamp(0, 1 << 30);
  }

  /// Day one → latest for [metric]; null without at least two readings from day one on.
  MetricChange? change(ProgressMetric metric) {
    final readings = fromDayOne.where((e) => metric.valueOf(e) != null).toList();
    if (readings.length < 2) return null;
    return _changeBetween(metric, readings.first, readings.last);
  }

  MetricChange _changeBetween(ProgressMetric metric, BodyMetricEntryModel from, BodyMetricEntryModel to) {
    final first = metric.valueOf(from)!;
    final last = metric.valueOf(to)!;
    return MetricChange(
      metric: metric,
      first: first,
      latest: last,
      unit: metric.unitFor(to),
      tone: metric.toneFor(last - first, goalType),
    );
  }

  /// What to say first: the weight, or the first metric that was measured again.
  MetricChange? get headline => changes.firstOrNull;

  /// Every metric's change since day one, in display order.
  List<MetricChange> get changes => [
        for (final m in ProgressMetric.values)
          if (change(m) case final c?) c,
      ];

  /// The changes that move towards the goal, biggest relative one first.
  List<MetricChange> get wins {
    double share(MetricChange c) => c.first == 0 ? 0 : (c.delta / c.first).abs();
    return changes.where((c) => c.tone == ChangeTone.good).toList()..sort((a, b) => share(b).compareTo(share(a)));
  }

  /// Every metric with at least one reading from day one on, in display order.
  List<ProgressMetric> get trackedMetrics =>
      ProgressMetric.values.where((m) => fromDayOne.any((e) => m.valueOf(e) != null)).toList();

  /// Chip groups that have data.
  List<MetricGroup> get trackedGroups {
    final tracked = trackedMetrics.toSet();
    return MetricGroup.values.where((g) => g.metrics.any(tracked.contains)).toList();
  }

  /// Chart points for [metric] from day one on.
  List<MetricPoint> series(ProgressMetric metric) => [
        for (final e in fromDayOne)
          if (metric.valueOf(e) case final v?)
            MetricPoint(date: dateOf(e), value: v, coachMeasured: measuredBy(e) == MeasuredBy.coach),
      ];

  /// Share (0–1) of the way to the target weight, from the day-one weight or, when that lies on the
  /// wrong side of a goal set later (92 kg on day one, 88 now, "build muscle to 90"), from the
  /// weight when the goal was set. Null without a target, or when the target goes against the goal.
  double? get targetProgress {
    final target = goal?.realTarget;
    if (target == null) return null;
    final start = [_startWeight, _weightWhenGoalWasSet].nonNulls.where((w) => goal!.leadsFrom(w)).firstOrNull;
    if (start == null) return null;
    final distance = start - target;
    if (distance.abs() < ProgressMetric.noChange) return null;
    final now = change(ProgressMetric.weight)?.latest ?? start;
    return ((start - now) / distance).clamp(0.0, 1.0);
  }

  double? get _weightWhenGoalWasSet {
    final setOn = goal?.updatedAt;
    if (setOn == null) return null;
    return fromDayOne.where((e) => setOn.calendarDaysSince(dateOf(e)) >= 0).map(ProgressMetric.weight.valueOf).nonNulls.lastOrNull;
  }

  /// The same way in kilos, to say it in words; null without a target.
  WayToTarget? get wayToTarget {
    final share = targetProgress;
    if (share == null) return null;
    // A share means there is a target and a weight to measure it from.
    final target = goal!.realTarget!;
    final left = (currentWeight! - target).abs();
    return WayToTarget(share: share, target: MetricValue(target, MetricValue.kg), left: MetricValue(left, MetricValue.kg));
  }

  /// The most recent weight (kg): the latest reading, or day one while it is the only one.
  double? get currentWeight => change(ProgressMetric.weight)?.latest ?? _startWeight;

  /// The first weight from day one on; day one itself may have been the tape only.
  double? get _startWeight => fromDayOne.map(ProgressMetric.weight.valueOf).nonNulls.firstOrNull;

  /// Check-ins newest first, each with what changed since the previous check-in.
  List<CheckIn> get timeline {
    final items = <CheckIn>[];
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final previous = i == 0 ? null : entries[i - 1];
      items.add(CheckIn(
        entry: entry,
        date: dateOf(entry),
        changes: previous == null ? const [] : _changesSince(previous, entry),
        isDayOne: identical(entry, baseline),
      ));
    }
    return items.reversed.toList();
  }

  /// Every metric [entry] has, with its change since the last reading of that metric and since
  /// day one (null when there is nothing to compare with). Drives the check-in report.
  List<CheckInReading> readingsOf(BodyMetricEntryModel entry) {
    final index = entries.indexWhere((e) => identical(e, entry));
    final start = baseline;
    final afterDayOne = start != null && index > entries.indexWhere((e) => identical(e, start));
    return [
      for (final m in ProgressMetric.values)
        if (m.valueOf(entry) case final value?)
          CheckInReading(
            metric: m,
            value: MetricValue(value, m.unitFor(entry)),
            sincePrevious: _changeFrom(m, _lastWith(m, before: index), entry),
            sinceDayOne: afterDayOne ? _changeFrom(m, start, entry) : null,
          ),
    ];
  }

  MetricChange? _changeFrom(ProgressMetric m, BodyMetricEntryModel? from, BodyMetricEntryModel to) =>
      from == null || m.valueOf(from) == null ? null : _changeBetween(m, from, to);

  /// Latest entry before index [before] that has [metric].
  BodyMetricEntryModel? _lastWith(ProgressMetric metric, {required int before}) {
    for (var i = before - 1; i >= 0; i--) {
      if (metric.valueOf(entries[i]) != null) return entries[i];
    }
    return null;
  }

  List<MetricChange> _changesSince(BodyMetricEntryModel previous, BodyMetricEntryModel entry) => [
        for (final m in ProgressMetric.values)
          if (m.valueOf(previous) != null && m.valueOf(entry) != null) _changeBetween(m, previous, entry),
      ];
}
