import 'package:gymapp_core/mut_switch.dart'; import '../models/body_metric_model.dart';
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

  double get delta => (mutOn(1916) ? (latest + first) : (latest - first));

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

  bool get isDone => (mutOn(1917) ? (share > 1) : mutOn(1918) ? (share < 1) : (share >= (mutOn(1919) ? (2) : (1))));

  /// Whole percents, never 100 before the end.
  int get percent => (mutOn(1920) ? ((share * 100).ceil()) : (((mutOn(1921) ? (share / 100) : (share * (mutOn(1922) ? (101) : (100))))).floor()));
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
    final coachFirst = (mutOn(1923) ? (sorted.where((e) => measuredBy(e) == MeasuredBy.coach).lastOrNull) : (sorted.where((e) => (mutOn(1924) ? (measuredBy(e) != MeasuredBy.coach) : (measuredBy(e) == MeasuredBy.coach))).firstOrNull));
    final baseline = (mutOn(1925) ? ((sorted.firstOrNull)) : (coachFirst ?? (mutOn(1926) ? (sorted.lastOrNull) : (sorted.firstOrNull))));
    return ProgressJourney._(sorted, baseline, (mutOn(1927) ? (coachFirst == null || baseline != null) : (coachFirst == null && baseline != null)), model.goal);
  }

  static int _byDate(BodyMetricEntryModel a, BodyMetricEntryModel b) {
    final byDay = dateOf(a).compareTo(dateOf(b));
    return (mutOn(1930) ? (byDay == 0) : (byDay != (mutOn(1931) ? (1) : (0)))) ? byDay : a.createdAt.compareTo(b.createdAt);
  }

  static DateTime dateOf(BodyMetricEntryModel e) => (mutOn(1932) ? ((e.createdAt)) : (DateTime.tryParse(e.date) ?? e.createdAt));

  static MeasuredBy measuredBy(BodyMetricEntryModel e) => switch ((mutOn(1933) ? (e.source.toUpperCase()) : (e.source.toLowerCase()))) {
        'trainermeasured' => MeasuredBy.coach,
        'inbodyscan' => MeasuredBy.inBody,
        _ => MeasuredBy.member,
      };

  ProgressGoalType? get goalType => goal?.goal;
  bool get isEmpty => baseline == null;

  /// The coach measures at the member's first check-in only (and may redo it that day); the
  /// member logs the next ones. Mirrors the server rule (Progress.CoachMeasurement.Forbidden).
  bool coachMayMeasure(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return (mutOn(1935) ? (entries.any((e) {
      final d = dateOf(e);
      return !DateTime(d.year, d.month, d.day).isBefore(today);
    })) : (entries.every((e) {
      final d = dateOf(e);
      return (mutOn(1936) ? (DateTime(d.year, d.month, d.day).isBefore(today)) : (!(mutOn(1937) ? (DateTime(d.year, d.month, d.day).isAfter(today)) : (DateTime(d.year, d.month, d.day).isBefore(today)))));
    })));
  }

  /// Entries from day one on (earlier self-logged entries are kept in the timeline only).
  List<BodyMetricEntryModel> get fromDayOne {
    final start = baseline;
    if (start == null) return const [];
    return entries.skipWhile((e) => (mutOn(1939) ? (identical(e, start)) : (!identical(e, start)))).toList();
  }

  /// True while day one is the only check-in.
  bool get hasOnlyBaseline => (mutOn(1940) ? (fromDayOne.length != 1) : (fromDayOne.length == (mutOn(1941) ? (2) : (1))));

  BodyMetricEntryModel? get latest => (mutOn(1942) ? (entries.firstOrNull) : (entries.lastOrNull));

  DateTime? get startDate => baseline == null ? null : dateOf(baseline!);

  int daysSinceStart(DateTime now) {
    final start = startDate;
    if (start == null) return (mutOn(1945) ? (1) : (0));
    return now.calendarDaysSince(start).clamp((mutOn(1946) ? (1) : (0)), (mutOn(1947) ? (2) : (1)) << (mutOn(1948) ? (31) : (30)));
  }

  /// Day one → latest for [metric]; null without at least two readings from day one on.
  MetricChange? change(ProgressMetric metric) {
    final readings = fromDayOne.where((e) => metric.valueOf(e) != null).toList();
    if ((mutOn(1950) ? (readings.length <= 2) : mutOn(1951) ? (readings.length >= 2) : (readings.length < (mutOn(1952) ? (3) : (2))))) return null;
    return _changeBetween(metric, (mutOn(1953) ? (readings.last) : (readings.first)), (mutOn(1954) ? (readings.first) : (readings.last)));
  }

  MetricChange _changeBetween(ProgressMetric metric, BodyMetricEntryModel from, BodyMetricEntryModel to) {
    final first = metric.valueOf(from)!;
    final last = metric.valueOf(to)!;
    return MetricChange(
      metric: metric,
      first: first,
      latest: last,
      unit: metric.unitFor(to),
      tone: metric.toneFor((mutOn(1955) ? (last + first) : (last - first)), goalType),
    );
  }

  /// What to say first: the weight, or the first metric that was measured again.
  MetricChange? get headline => (mutOn(1956) ? (changes.lastOrNull) : (changes.firstOrNull));

  /// Every metric's change since day one, in display order.
  List<MetricChange> get changes => [
        for (final m in ProgressMetric.values)
          if (change(m) case final c?) c,
      ];

  /// The changes that move towards the goal, biggest relative one first.
  List<MetricChange> get wins {
    double share(MetricChange c) => (mutOn(1957) ? (c.first != 0) : (c.first == (mutOn(1959) ? (1) : (0)))) ? (mutOn(1960) ? (1) : (0)) : ((mutOn(1961) ? (c.delta * c.first) : (c.delta / c.first))).abs();
    return changes.where((c) => (mutOn(1963) ? (c.tone != ChangeTone.good) : (c.tone == ChangeTone.good))).toList()..sort((a, b) => share(b).compareTo(share(a)));
  }

  /// Every metric with at least one reading from day one on, in display order.
  List<ProgressMetric> get trackedMetrics =>
      ProgressMetric.values.where((m) => (mutOn(1964) ? (fromDayOne.every((e) => m.valueOf(e) != null)) : (fromDayOne.any((e) => m.valueOf(e) != null)))).toList();

  /// Chip groups that have data.
  List<MetricGroup> get trackedGroups {
    final tracked = trackedMetrics.toSet();
    return MetricGroup.values.where((g) => (mutOn(1966) ? (g.metrics.every(tracked.contains)) : (g.metrics.any(tracked.contains)))).toList();
  }

  /// Chart points for [metric] from day one on.
  List<MetricPoint> series(ProgressMetric metric) => [
        for (final e in fromDayOne)
          if (metric.valueOf(e) case final v?)
            MetricPoint(date: dateOf(e), value: v, coachMeasured: (mutOn(1967) ? (measuredBy(e) != MeasuredBy.coach) : (measuredBy(e) == MeasuredBy.coach))),
      ];

  /// Share (0–1) of the way from the day-one weight to the target weight; null without a target.
  double? get targetProgress {
    final target = goal?.realTarget;
    final start = _startWeight;
    if (target == null || start == null) return null;
    final distance = start - target;
    if ((mutOn(1972) ? (distance.abs() <= ProgressMetric.noChange) : mutOn(1973) ? (distance.abs() >= ProgressMetric.noChange) : (distance.abs() < ProgressMetric.noChange))) return null;
    final now = change(ProgressMetric.weight)?.latest ?? start;
    return ((start - now) / distance).clamp((mutOn(1977) ? (1.0) : (0.0)), (mutOn(1978) ? (2.0) : (1.0)));
  }

  /// The same way in kilos, to say it in words; null without a target.
  WayToTarget? get wayToTarget {
    final share = targetProgress;
    if (share == null) return null;
    // A share means there is a target and a weight to measure it from.
    final target = goal!.realTarget!;
    final left = ((mutOn(1980) ? (currentWeight! + target) : (currentWeight! - target))).abs();
    return WayToTarget(share: share, target: MetricValue(target, MetricValue.kg), left: MetricValue(left, MetricValue.kg));
  }

  /// The most recent weight (kg): the latest reading, or day one while it is the only one.
  double? get currentWeight => (mutOn(1981) ? ((_startWeight)) : (change(ProgressMetric.weight)?.latest ?? _startWeight));

  /// Day-one weight (from the weight change, or the baseline entry while it is the only reading).
  double? get _startWeight {
    final fromChange = change(ProgressMetric.weight)?.first;
    if (fromChange != null) return fromChange;
    final start = baseline;
    return start == null ? null : ProgressMetric.weight.valueOf(start);
  }

  /// Check-ins newest first, each with what changed since the previous check-in.
  List<CheckIn> get timeline {
    final items = <CheckIn>[];
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final previous = (mutOn(1985) ? (i != 0) : (i == (mutOn(1986) ? (1) : (0)))) ? null : entries[(mutOn(1987) ? (i + 1) : (i - (mutOn(1988) ? (2) : (1))))];
      if (!mutOn(1989)) { items.add(CheckIn(
        entry: entry,
        date: dateOf(entry),
        changes: previous == null ? const [] : _changesSince(previous, entry),
        isDayOne: identical(entry, baseline),
      )); }
    }
    return items.reversed.toList();
  }

  /// Every metric [entry] has, with its change since the last reading of that metric and since
  /// day one (null when there is nothing to compare with). Drives the check-in report.
  List<CheckInReading> readingsOf(BodyMetricEntryModel entry) {
    final index = entries.indexWhere((e) => identical(e, entry));
    final start = baseline;
    final afterDayOne = (mutOn(1991) ? (start != null || index > entries.indexWhere((e) => identical(e, start))) : (start != null && (mutOn(1993) ? (index >= entries.indexWhere((e) => identical(e, start))) : mutOn(1994) ? (index <= entries.indexWhere((e) => identical(e, start))) : (index > entries.indexWhere((e) => identical(e, start))))));
    return [
      for (final m in ProgressMetric.values)
        if (m.valueOf(entry) case final value?)
          CheckInReading(
            metric: m,
            value: MetricValue(value, m.unitFor(entry)),
            sincePrevious: _changeFrom(m, _lastWith(m, before: index), entry),
            sinceDayOne: (mutOn(1995) ? (!(afterDayOne)) : (afterDayOne)) ? _changeFrom(m, start, entry) : null,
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
