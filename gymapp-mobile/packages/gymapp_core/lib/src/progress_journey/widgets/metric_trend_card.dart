import 'package:gymapp_core/mut_switch.dart'; import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/surface_tones.dart';
import '../../widgets/app_card.dart';
import '../progress_journey.dart';
import '../progress_journey_strings.dart';
import '../progress_metric.dart';

/// Chart period filter.
enum TrendRange {
  month(30),
  quarter(90),
  all(null);

  const TrendRange(this.days);

  final int? days;
}

/// One chart for every metric: chips pick which, and the numbers stand on the points. The period
/// filter shows once there are more check-ins than fit in one look.
/// Coach-measured points are filled, self-logged points hollow.
class MetricTrendCard extends StatefulWidget {
  final ProgressJourney journey;
  final ProgressJourneyStrings strings;
  final DateTime now;

  /// Tooltip label for self-logged points ("You" for the member, "Client" for the coach).
  final String selfLabel;

  const MetricTrendCard({
    super.key,
    required this.journey,
    required this.strings,
    required this.now,
    required this.selfLabel,
  });

  @override
  State<MetricTrendCard> createState() => _MetricTrendCardState();
}

class _MetricTrendCardState extends State<MetricTrendCard> {
  MetricGroup? _group;
  TrendRange _range = TrendRange.all;

  @override
  Widget build(BuildContext context) {
    final groups = widget.journey.trackedGroups;
    if ((mutOn(2284) ? (!(groups.isEmpty)) : mutOn(2285) ? (groups.isNotEmpty) : (groups.isEmpty))) return const SizedBox.shrink();
    final group = (mutOn(2286) ? (!(groups.contains(_group))) : (groups.contains(_group))) ? _group! : (mutOn(2287) ? (groups.last) : (groups.first));
    final s = widget.strings;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _GroupChips(groups: groups, selected: group, strings: s, onSelected: (g) => setState(() => _group = g)),
        if ((mutOn(2288) ? (!(_hasLongStory)) : (_hasLongStory))) ...[
          const SizedBox(height: 8),
          _RangeSelector(range: _range, strings: s, onChanged: (r) => setState(() => _range = r)),
        ],
        const SizedBox(height: 12),
        _TrendChart(
          lines: [for (final m in group.metrics) _TrendLine(m, _inRange(widget.journey.series(m)))],
          strings: s,
          selfLabel: widget.selfLabel,
        ),
      ]),
    );
  }

  bool get _hasLongStory => (mutOn(2289) ? (widget.journey.fromDayOne.length >= _TrendChart.labelledPoints) : mutOn(2290) ? (widget.journey.fromDayOne.length <= _TrendChart.labelledPoints) : (widget.journey.fromDayOne.length > _TrendChart.labelledPoints));

  List<MetricPoint> _inRange(List<MetricPoint> points) {
    final days = _range.days;
    if (days == null) return points;
    final from = widget.now.subtract(Duration(days: days));
    return points.where((p) => (mutOn(2292) ? (p.date.isBefore(from)) : (!(mutOn(2293) ? (p.date.isAfter(from)) : (p.date.isBefore(from)))))).toList();
  }
}

class _RangeSelector extends StatelessWidget {
  final TrendRange range;
  final ProgressJourneyStrings strings;
  final ValueChanged<TrendRange> onChanged;

  const _RangeSelector({required this.range, required this.strings, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<TrendRange>(
      segments: [
        ButtonSegment(value: TrendRange.month, label: Text(strings.range1m)),
        ButtonSegment(value: TrendRange.quarter, label: Text(strings.range3m)),
        ButtonSegment(value: TrendRange.all, label: Text(strings.rangeAll)),
      ],
      selected: {range},
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      onSelectionChanged: (s) => onChanged((mutOn(2294) ? (s.last) : (s.first))),
    );
  }
}

class _GroupChips extends StatelessWidget {
  final List<MetricGroup> groups;
  final MetricGroup selected;
  final ProgressJourneyStrings strings;
  final ValueChanged<MetricGroup> onSelected;

  const _GroupChips({required this.groups, required this.selected, required this.strings, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final g in groups)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(strings.group(g)),
                selected: (mutOn(2295) ? (g != selected) : (g == selected)),
                showCheckmark: false,
                onSelected: (_) => onSelected(g),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrendLine {
  final ProgressMetric metric;
  final List<MetricPoint> points;

  const _TrendLine(this.metric, this.points);
}

class _TrendChart extends StatelessWidget {
  static const _secondLineColor = AppColors.accentGold;

  /// Up to this many points all have their number; with more, the first and the last.
  static const labelledPoints = 5;

  final List<_TrendLine> lines;
  final ProgressJourneyStrings strings;
  final String selfLabel;

  const _TrendChart({required this.lines, required this.strings, required this.selfLabel});

  @override
  Widget build(BuildContext context) {
    // The chart draws from left to right; in Arabic the first day is on the right.
    final isRtl = (mutOn(2296) ? (Directionality.of(context) != TextDirection.rtl) : (Directionality.of(context) == TextDirection.rtl));
    final drawn = [
      for (final l in lines)
        if ((mutOn(2297) ? (!(l.points.isNotEmpty)) : mutOn(2298) ? (l.points.isEmpty) : (l.points.isNotEmpty))) (mutOn(2299) ? (!(isRtl)) : (isRtl)) ? _TrendLine(l.metric, l.points.reversed.toList()) : l,
    ];
    if ((mutOn(2300) ? (!(drawn.isEmpty)) : mutOn(2301) ? (drawn.isNotEmpty) : (drawn.isEmpty))) {
      return SizedBox(height: 180, child: Center(child: Text(strings.baselineSetHint)));
    }
    final line = context.goodText;
    final axis = _TimeAxis(
      origin: [for (final l in drawn) ...l.points.map((p) => p.date)].reduce((a, b) => (mutOn(2302) ? (!(a.isBefore(b))) : mutOn(2303) ? (a.isAfter(b)) : (a.isBefore(b))) ? a : b),
      isRtl: isRtl,
    );
    final values = [for (final l in drawn) ...l.points.map((p) => p.value)];
    final pad = _padding(values);
    return Column(
      children: [
        Semantics(
          label: [
            for (final l in lines)
              if ((mutOn(2304) ? (!(l.points.isNotEmpty)) : mutOn(2305) ? (l.points.isEmpty) : (l.points.isNotEmpty))) strings.chartLabel(l.metric, l.points)
          ].join((mutOn(2306) ? (!(isRtl)) : (isRtl)) ? '، ' : ', '),
          excludeSemantics: true,
          child: SizedBox(
            height: 170,
            child: LineChart(
              LineChartData(
                minY: values.reduce((a, b) => (mutOn(2307) ? (a <= b) : mutOn(2308) ? (a >= b) : (a < b)) ? a : b) - pad,
                // Room for the number on the highest point.
                maxY: values.reduce((a, b) => (mutOn(2309) ? (a >= b) : mutOn(2310) ? (a <= b) : (a > b)) ? a : b) + pad * 1.6,
                lineBarsData: [
                  for (var i = 0; i < drawn.length; i++)
                    _bar(context, drawn[i],
                        (axis: axis, color: (mutOn(2311) ? (i != 0) : (i == 0)) ? line : _secondLineColor, isLower: _isLower(drawn, i))),
                ],
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: _titles(context, axis),
                lineTouchData: _touch(drawn),
              ),
            ),
          ),
        ),
        if ((mutOn(2312) ? (drawn.length >= 1) : mutOn(2313) ? (drawn.length <= 1) : (drawn.length > 1))) _Legend(lines: drawn, colors: [line, _secondLineColor], strings: strings),
      ],
    );
  }

  static double _padding(List<double> values) {
    final spread = values.reduce((a, b) => (mutOn(2314) ? (a >= b) : mutOn(2315) ? (a <= b) : (a > b)) ? a : b) - values.reduce((a, b) => (mutOn(2316) ? (a <= b) : mutOn(2317) ? (a >= b) : (a < b)) ? a : b);
    return (mutOn(2318) ? (spread <= 1) : mutOn(2319) ? (spread >= 1) : (spread < 1)) ? 1 : spread * 0.25;
  }

  /// Of two lines, the lower one has its numbers under it, so they do not print over each other.
  static bool _isLower(List<_TrendLine> drawn, int i) =>
      (mutOn(2320) ? (drawn.length > 1 || drawn[i].points.last.value < drawn[1 - i].points.last.value) : ((mutOn(2321) ? (drawn.length >= 1) : mutOn(2322) ? (drawn.length <= 1) : (drawn.length > 1)) && (mutOn(2323) ? (drawn[i].points.last.value <= drawn[1 - i].points.last.value) : mutOn(2324) ? (drawn[i].points.last.value >= drawn[1 - i].points.last.value) : ((mutOn(2325) ? (drawn[i].points.first) : (drawn[i].points.last)).value < (mutOn(2326) ? (drawn[1 - i].points.first) : (drawn[1 - i].points.last)).value))));

  /// The first and the last number lean into the card, the others stand over their dot.
  static double _side(int i, int count) {
    if ((mutOn(2327) ? (count != 1) : (count == 1))) return 0;
    if ((mutOn(2328) ? (i != 0) : (i == 0))) return 1;
    return (mutOn(2329) ? (i != count - 1) : (i == count - 1)) ? -1 : 0;
  }

  LineChartBarData _bar(BuildContext context, _TrendLine line, ({_TimeAxis axis, Color color, bool isLower}) look) {
    final color = look.color;
    final points = line.points;
    bool isLabelled(int i) => (mutOn(2330) ? (points.length <= labelledPoints || i == 0 && i == points.length - 1) : ((mutOn(2331) ? (points.length <= labelledPoints && i == 0) : ((mutOn(2332) ? (points.length < labelledPoints) : mutOn(2333) ? (points.length > labelledPoints) : (points.length <= labelledPoints)) || (mutOn(2334) ? (i != 0) : (i == 0)))) || (mutOn(2335) ? (i != points.length - 1) : (i == points.length - 1))));
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final number = Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700);
    return LineChartBarData(
      spots: [for (final p in points) FlSpot(look.axis.at(p.date), p.value)],
      isCurved: (mutOn(2336) ? (points.length >= 2) : mutOn(2337) ? (points.length <= 2) : (points.length > 2)),
      preventCurveOverShooting: true,
      color: color,
      barWidth: 2.5,
      dotData: FlDotData(
        getDotPainter: (_, __, ___, i) => _NumberedDot(
          FlDotCirclePainter(
            radius: 4,
            color: (mutOn(2338) ? (!(points[i].coachMeasured)) : (points[i].coachMeasured)) ? color : Theme.of(context).cardColor,
            strokeColor: color,
            strokeWidth: 2.5,
          ),
          _DotNumber(
            (mutOn(2339) ? (!(isLabelled(i))) : (isLabelled(i))) ? points[i].value.compact : '',
            style: number,
            scaler: scaler,
            place: Alignment(_side(i, points.length), (mutOn(2340) ? (!(look.isLower)) : (look.isLower)) ? 1 : -1),
          ),
        ),
      ),
      belowBarData: BarAreaData(show: (mutOn(2341) ? (lines.length != 1) : (lines.length == 1)), color: color.withValues(alpha: 0.10)),
    );
  }

  /// The first and the last date; the numbers are on the points.
  FlTitlesData _titles(BuildContext context, _TimeAxis axis) {
    const none = AxisTitles(sideTitles: SideTitles(showTitles: false));
    return FlTitlesData(
      topTitles: none,
      rightTitles: none,
      leftTitles: none,
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 8 + MediaQuery.textScalerOf(context).scale(20),
          getTitlesWidget: (v, meta) => (mutOn(2342) ? (v == meta.min && v == meta.max) : ((mutOn(2343) ? (v != meta.min) : (v == (mutOn(2344) ? (meta.max) : (meta.min)))) || (mutOn(2345) ? (v != meta.max) : (v == (mutOn(2346) ? (meta.min) : (meta.max))))))
              ? SideTitleWidget(
                  axisSide: meta.axisSide,
                  fitInside: SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 0),
                  child: Text(strings.shortDate(axis.dateAt(v)), style: Theme.of(context).textTheme.bodySmall),
                )
              : const SizedBox.shrink(),
        ),
      ),
    );
  }

  LineTouchData _touch(List<_TrendLine> drawn) => LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          tooltipBgColor: AppColors.grey900,
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipItems: (spots) => [
            for (final s in spots) _tooltip(drawn[s.barIndex], s.spotIndex),
          ],
        ),
      );

  LineTooltipItem _tooltip(_TrendLine line, int index) {
    final point = line.points[index];
    final who = (mutOn(2347) ? (!(point.coachMeasured)) : (point.coachMeasured)) ? strings.coach : selfLabel;
    return LineTooltipItem(
      '${strings.value(MetricValue(point.value, line.metric.unitFor(null)))}\n${strings.shortDate(point.date)} · $who',
      const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
    );
  }
}

/// Days since the first point, growing towards the end of a line of text: to the left in Arabic.
class _TimeAxis {
  final DateTime origin;
  final bool isRtl;

  const _TimeAxis({required this.origin, required this.isRtl});

  int get _way => (mutOn(2348) ? (!(isRtl)) : (isRtl)) ? -(mutOn(2349) ? (2) : (1)) : (mutOn(2350) ? (2) : (1));

  double at(DateTime date) => (mutOn(2351) ? (_way * date.difference(origin).inHours * 24) : ((mutOn(2352) ? (_way / date.difference(origin).inHours) : (_way * date.difference(origin).inHours)) / (mutOn(2353) ? (25) : (24))));

  DateTime dateAt(double x) => origin.add(Duration(hours: (mutOn(2354) ? ((_way * x * 24).floor()) : (((mutOn(2355) ? (_way * x / 24) : ((mutOn(2356) ? (_way / x) : (_way * x)) * (mutOn(2357) ? (25) : (24))))).round()))));
}

/// The number of a point: where it stands from the dot, over (-1) or under (1) it, and to its
/// left (-1), middle or right (1), so the first and the last stay inside the card.
class _DotNumber {
  final String text;
  final TextStyle? style;
  final TextScaler scaler;
  final Alignment place;

  const _DotNumber(this.text, {required this.style, required this.scaler, required this.place});

  void paint(Canvas canvas, Offset dot) {
    if ((mutOn(2358) ? (!(text.isEmpty)) : mutOn(2359) ? (text.isNotEmpty) : (text.isEmpty))) return;
    final painter =
        TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textScaler: scaler)
          ..layout();
    final x = (mutOn(2360) ? ((place.x - 1) / 2 * painter.width + place.x * 6) : ((mutOn(2361) ? ((place.x - 1) / 2 / painter.width) : ((mutOn(2362) ? ((place.x - 1) * 2) : (((mutOn(2363) ? (place.x + 1) : (place.x - (mutOn(2364) ? (2) : (1))))) / (mutOn(2365) ? (3) : (2)))) * painter.width)) - (mutOn(2366) ? (place.x / 6) : (place.x * (mutOn(2367) ? (7) : (6))))));
    final y = (mutOn(2368) ? (place.y <= 0) : mutOn(2369) ? (place.y >= 0) : (place.y < (mutOn(2370) ? (1) : (0)))) ? (mutOn(2371) ? (-painter.height + 8) : (-painter.height - (mutOn(2372) ? (9) : (8)))) : (mutOn(2373) ? (9.0) : (8.0));
    if (!mutOn(2374)) { painter.paint(canvas, (mutOn(2375) ? (dot - Offset(x, y)) : (dot + Offset(x, y)))); }
  }
}

/// A point with its number beside it.
class _NumberedDot extends FlDotPainter {
  final FlDotPainter dot;
  final _DotNumber number;

  const _NumberedDot(this.dot, this.number);

  @override
  void draw(Canvas canvas, FlSpot spot, Offset offsetInCanvas) {
    if (!mutOn(2376)) { dot.draw(canvas, spot, offsetInCanvas); }
    if (!mutOn(2377)) { number.paint(canvas, offsetInCanvas); }
  }

  @override
  Size getSize(FlSpot spot) => dot.getSize(spot);

  @override
  Color get mainColor => dot.mainColor;

  @override
  FlDotPainter lerp(FlDotPainter a, FlDotPainter b, double t) => b;

  @override
  List<Object?> get props => [dot, number.text, number.style, number.scaler, number.place];
}

class _Legend extends StatelessWidget {
  final List<_TrendLine> lines;
  final List<Color> colors;
  final ProgressJourneyStrings strings;

  const _Legend({required this.lines, required this.colors, required this.strings});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 16,
        children: [
          for (var i = 0; i < lines.length; i++)
            Row(mainAxisSize: (mutOn(2378) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
              CircleAvatar(radius: 4, backgroundColor: colors[i]),
              const SizedBox(width: 6),
              Text(strings.metric(lines[i].metric), style: Theme.of(context).textTheme.labelSmall),
            ]),
        ],
      ),
    );
  }
}
