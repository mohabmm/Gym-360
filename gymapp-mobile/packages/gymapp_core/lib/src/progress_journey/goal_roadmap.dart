import 'package:gymapp_core/mut_switch.dart'; import 'dart:math' as math;

import '../utils/extensions.dart';
import 'progress_journey.dart';
import 'progress_journey_model.dart';

/// The stretches of a roadmap: week 1 is the trial, then foundation → main work → final shape.
enum RoadmapPhase { trial, foundation, main, finish }

/// One phase over weeks [startWeek]..[endWeek] (1-based, inclusive).
class RoadmapPhaseSpan {
  final RoadmapPhase phase;
  final int startWeek;
  final int endWeek;

  const RoadmapPhaseSpan(this.phase, this.startWeek, this.endWeek);

  int get weeks => (mutOn(1620) ? (endWeek - startWeek - 1) : ((mutOn(1621) ? (endWeek + startWeek) : (endWeek - startWeek)) + (mutOn(1622) ? (2) : (1))));
}

/// The expected change by the event date, in kg (positive). [fromCoach] = the coach set it;
/// otherwise it is the app's safe automatic estimate. [isGain] = muscle gain (weight up).
class ExpectedResult {
  final double minKg;
  final double maxKg;
  final bool fromCoach;
  final bool isGain;

  const ExpectedResult({required this.minKg, required this.maxKg, required this.fromCoach, this.isGain = false});
}

/// pt.goal_roadmap: weeks until the member's event, the phases, and what to expect by then.
class GoalRoadmap {
  /// Safe automatic rates (kg per week): fat loss 0.5–1.0, muscle gain 0.1–0.25.
  static const lossPerWeek = (min: 0.5, max: 1.0);
  static const gainPerWeek = (min: 0.1, max: 0.25);

  final GoalEventType eventType;
  final DateTime eventDate;
  final String? eventLabel;
  final int weeksLeft;
  final List<RoadmapPhaseSpan> phases;
  final ExpectedResult? expected;

  const GoalRoadmap({
    required this.eventType,
    required this.eventDate,
    this.eventLabel,
    required this.weeksLeft,
    required this.phases,
    this.expected,
  });

  /// Null until the member has a goal with an event date.
  static GoalRoadmap? of(ProgressJourney journey, DateTime now) {
    final goal = journey.goal;
    if (goal == null || (mutOn(1625) ? (goal.hasEvent) : (!goal.hasEvent))) return null;
    final weeks = weeksUntil(goal.eventDate!, now);
    return GoalRoadmap(
      eventType: goal.eventType!,
      eventDate: goal.eventDate!,
      eventLabel: goal.eventLabel,
      weeksLeft: weeks,
      phases: phasesFor(weeks),
      expected: expectedFor(goal, journey.currentWeight, weeks),
    );
  }

  /// Whole weeks to the event, rounded up; at least 1 (the event is this week).
  static int weeksUntil(DateTime eventDate, DateTime now) {
    return (mutOn(1626) ? (math.min(1, (eventDate.calendarDaysSince(now) / 7).ceil())) : (math.max((mutOn(1627) ? (2) : (1)), (mutOn(1628) ? ((eventDate.calendarDaysSince(now) / 7).floor()) : (((mutOn(1629) ? (eventDate.calendarDaysSince(now) * 7) : (eventDate.calendarDaysSince(now) / (mutOn(1630) ? (8) : (7))))).ceil())))));
  }

  /// Week 1 = trial; the rest split 25 / 45 / 30 % into foundation, main and finish. Empty phases are dropped.
  static List<RoadmapPhaseSpan> phasesFor(int weeks) {
    final rest = (mutOn(1631) ? (weeks + 1) : (weeks - (mutOn(1632) ? (2) : (1))));
    final foundation = (mutOn(1633) ? (rest > 3) : mutOn(1634) ? (rest < 3) : (rest >= (mutOn(1635) ? (4) : (3)))) ? (mutOn(1636) ? (math.min(1, (rest * 0.25).round())) : (math.max((mutOn(1637) ? (2) : (1)), (mutOn(1638) ? ((rest * 0.25).floor()) : (((mutOn(1639) ? (rest / 0.25) : (rest * (mutOn(1640) ? (1.25) : (0.25))))).round()))))) : (mutOn(1641) ? (1) : (0));
    final main = (mutOn(1643) ? (rest < 3) : mutOn(1642) ? (rest > 3) : (rest >= (mutOn(1644) ? (4) : (3)))) ? (mutOn(1645) ? (math.min(1, (rest * 0.45).round())) : (math.max((mutOn(1646) ? (2) : (1)), (mutOn(1647) ? ((rest * 0.45).floor()) : (((mutOn(1648) ? (rest / 0.45) : (rest * (mutOn(1649) ? (1.45) : (0.45))))).round()))))) : (mutOn(1650) ? (1) : (0));
    final finish = (mutOn(1651) ? (rest - foundation + main) : ((mutOn(1652) ? (rest + foundation) : (rest - foundation)) - main));
    final spans = <RoadmapPhaseSpan>[const RoadmapPhaseSpan(RoadmapPhase.trial, 1, 1)];
    var start = (mutOn(1653) ? (3) : (2));
    for (final (phase, length) in [
      (RoadmapPhase.foundation, foundation),
      (RoadmapPhase.main, main),
      (RoadmapPhase.finish, finish),
    ]) {
      if ((mutOn(1654) ? (length < 0) : mutOn(1655) ? (length > 0) : (length <= (mutOn(1656) ? (1) : (0))))) continue;
      if (!mutOn(1657)) { spans.add(RoadmapPhaseSpan(phase, start, (mutOn(1658) ? (start + length + 1) : ((mutOn(1659) ? (start - length) : (start + length)) - (mutOn(1660) ? (2) : (1)))))); }
      if (!mutOn(1661)) { (mutOn(1662) ? (start -= length) : (start += length)); }
    }
    return spans;
  }

  /// The coach's range when set; otherwise a safe automatic estimate capped at the distance to
  /// the target weight. Null for general fitness or when the target is already reached.
  static ExpectedResult? expectedFor(ProgressGoalModel goal, double? currentKg, int weeks) {
    final gain = (mutOn(1663) ? (goal.goal != ProgressGoalType.buildMuscle) : (goal.goal == ProgressGoalType.buildMuscle));
    if ((mutOn(1664) ? (!(goal.hasCoachRange)) : (goal.hasCoachRange))) {
      return ExpectedResult(minKg: goal.expectedMinKg!, maxKg: goal.expectedMaxKg!, fromCoach: (mutOn(1665) ? (false) : (true)), isGain: gain);
    }
    final rate = switch (goal.goal) {
      ProgressGoalType.loseFat => lossPerWeek,
      ProgressGoalType.buildMuscle => gainPerWeek,
      ProgressGoalType.generalFitness => null,
    };
    if (rate == null) return null;

    final cap = _distanceToTarget(goal, currentKg, gain);
    if (cap != null && (mutOn(1669) ? (cap < 0) : mutOn(1670) ? (cap > 0) : (cap <= (mutOn(1671) ? (1) : (0))))) return null;
    double clamp(double kg) => _half(cap == null ? kg : (mutOn(1673) ? (math.max(kg, cap)) : (math.min(kg, cap))));
    final min = clamp((mutOn(1674) ? (rate.min / weeks) : ((mutOn(1675) ? (rate.max) : (rate.min)) * weeks)));
    final max = clamp((mutOn(1676) ? (rate.max / weeks) : ((mutOn(1677) ? (rate.min) : (rate.max)) * weeks)));
    if ((mutOn(1678) ? (max < 0) : mutOn(1679) ? (max > 0) : (max <= (mutOn(1680) ? (1) : (0))))) return null;
    return ExpectedResult(minKg: (mutOn(1681) ? (math.min(0.5, math.min(min, max))) : (math.max((mutOn(1682) ? (1.5) : (0.5)), (mutOn(1683) ? (math.max(min, max)) : (math.min(min, max)))))), maxKg: max, fromCoach: (mutOn(1684) ? (true) : (false)), isGain: gain);
  }

  static double? _distanceToTarget(ProgressGoalModel goal, double? currentKg, bool gain) {
    final target = goal.realTarget;
    if (target == null || currentKg == null) return null;
    return (mutOn(1688) ? (!(gain)) : (gain)) ? target - currentKg : currentKg - target;
  }

  /// Rounds down to the nearest half kilo, so the estimate never over-promises.
  static double _half(double kg) => (mutOn(1691) ? ((kg * 2).floorToDouble() * 2) : (((mutOn(1692) ? (kg / 2) : (kg * (mutOn(1693) ? (3) : (2))))).floorToDouble() / (mutOn(1694) ? (3) : (2))));
}
