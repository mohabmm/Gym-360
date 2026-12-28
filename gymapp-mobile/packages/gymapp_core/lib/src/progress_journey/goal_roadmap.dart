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

  int get weeks => (mutOn(1626) ? (endWeek - startWeek - 1) : ((mutOn(1627) ? (endWeek + startWeek) : (endWeek - startWeek)) + (mutOn(1628) ? (2) : (1))));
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

  /// Null until the member has a goal with an event date, and again once that day is over.
  static GoalRoadmap? of(ProgressJourney journey, DateTime now) {
    final goal = journey.goal;
    if (goal == null || (mutOn(1631) ? (goal.hasEvent) : (!goal.hasEvent))) return null;
    if (now.calendarDaysSince(goal.eventDate!) > (mutOn(1634) ? (1) : (0))) return null;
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
    return (mutOn(1635) ? (math.min(1, (eventDate.calendarDaysSince(now) / 7).ceil())) : (math.max((mutOn(1636) ? (2) : (1)), (mutOn(1637) ? ((eventDate.calendarDaysSince(now) / 7).floor()) : (((mutOn(1638) ? (eventDate.calendarDaysSince(now) * 7) : (eventDate.calendarDaysSince(now) / (mutOn(1639) ? (8) : (7))))).ceil())))));
  }

  /// Week 1 = trial; the rest split 25 / 45 / 30 % into foundation, main and finish. Empty phases are dropped.
  static List<RoadmapPhaseSpan> phasesFor(int weeks) {
    final rest = (mutOn(1640) ? (weeks + 1) : (weeks - (mutOn(1641) ? (2) : (1))));
    final foundation = (mutOn(1642) ? (rest > 3) : mutOn(1643) ? (rest < 3) : (rest >= (mutOn(1644) ? (4) : (3)))) ? (mutOn(1645) ? (math.min(1, (rest * 0.25).round())) : (math.max((mutOn(1646) ? (2) : (1)), (mutOn(1647) ? ((rest * 0.25).floor()) : (((mutOn(1648) ? (rest / 0.25) : (rest * (mutOn(1649) ? (1.25) : (0.25))))).round()))))) : (mutOn(1650) ? (1) : (0));
    final main = (mutOn(1652) ? (rest < 3) : mutOn(1651) ? (rest > 3) : (rest >= (mutOn(1653) ? (4) : (3)))) ? (mutOn(1654) ? (math.min(1, (rest * 0.45).round())) : (math.max((mutOn(1655) ? (2) : (1)), (mutOn(1656) ? ((rest * 0.45).floor()) : (((mutOn(1657) ? (rest / 0.45) : (rest * (mutOn(1658) ? (1.45) : (0.45))))).round()))))) : (mutOn(1659) ? (1) : (0));
    final finish = (mutOn(1660) ? (rest - foundation + main) : ((mutOn(1661) ? (rest + foundation) : (rest - foundation)) - main));
    final spans = <RoadmapPhaseSpan>[const RoadmapPhaseSpan(RoadmapPhase.trial, 1, 1)];
    var start = (mutOn(1662) ? (3) : (2));
    for (final (phase, length) in [
      (RoadmapPhase.foundation, foundation),
      (RoadmapPhase.main, main),
      (RoadmapPhase.finish, finish),
    ]) {
      if ((mutOn(1663) ? (length < 0) : mutOn(1664) ? (length > 0) : (length <= (mutOn(1665) ? (1) : (0))))) continue;
      if (!mutOn(1666)) { spans.add(RoadmapPhaseSpan(phase, start, (mutOn(1667) ? (start + length + 1) : ((mutOn(1668) ? (start - length) : (start + length)) - (mutOn(1669) ? (2) : (1)))))); }
      if (!mutOn(1670)) { (mutOn(1671) ? (start -= length) : (start += length)); }
    }
    return spans;
  }

  /// The coach's range when set; otherwise a safe automatic estimate capped at the distance to
  /// the target weight. Null for general fitness or when the target is already reached.
  static ExpectedResult? expectedFor(ProgressGoalModel goal, double? currentKg, int weeks) {
    final gain = (mutOn(1672) ? (goal.goal != ProgressGoalType.buildMuscle) : (goal.goal == ProgressGoalType.buildMuscle));
    if ((mutOn(1673) ? (!(goal.hasCoachRange)) : (goal.hasCoachRange))) {
      return ExpectedResult(minKg: goal.expectedMinKg!, maxKg: goal.expectedMaxKg!, fromCoach: (mutOn(1674) ? (false) : (true)), isGain: gain);
    }
    final rate = switch (goal.goal) {
      ProgressGoalType.loseFat => lossPerWeek,
      ProgressGoalType.buildMuscle => gainPerWeek,
      ProgressGoalType.generalFitness => null,
    };
    if (rate == null) return null;

    final cap = distanceToTarget(goal, currentKg);
    if (cap != null && (mutOn(1678) ? (cap < 0) : mutOn(1679) ? (cap > 0) : (cap <= (mutOn(1680) ? (1) : (0))))) return null;
    double clamp(double kg) => _half(cap == null ? kg : (mutOn(1682) ? (math.max(kg, cap)) : (math.min(kg, cap))));
    final min = clamp((mutOn(1683) ? (rate.min / weeks) : ((mutOn(1684) ? (rate.max) : (rate.min)) * weeks)));
    final max = clamp((mutOn(1685) ? (rate.max / weeks) : ((mutOn(1686) ? (rate.min) : (rate.max)) * weeks)));
    if ((mutOn(1687) ? (max < 0) : mutOn(1688) ? (max > 0) : (max <= (mutOn(1689) ? (1) : (0))))) return null;
    return ExpectedResult(minKg: (mutOn(1690) ? (math.min(0.5, math.min(min, max))) : (math.max((mutOn(1691) ? (1.5) : (0.5)), (mutOn(1692) ? (math.max(min, max)) : (math.min(min, max)))))), maxKg: max, fromCoach: (mutOn(1693) ? (true) : (false)), isGain: gain);
  }

  /// Kilos still to lose, or to gain for a muscle goal; zero or less once the target is reached.
  static double? distanceToTarget(ProgressGoalModel goal, double? currentKg) {
    final target = goal.realTarget;
    if (target == null || currentKg == null) return null;
    return (mutOn(1697) ? (goal.goal != ProgressGoalType.buildMuscle) : (goal.goal == ProgressGoalType.buildMuscle)) ? target - currentKg : currentKg - target;
  }

  /// Rounds down to the nearest half kilo, so the estimate never over-promises.
  static double _half(double kg) => (mutOn(1700) ? ((kg * 2).floorToDouble() * 2) : (((mutOn(1701) ? (kg / 2) : (kg * (mutOn(1702) ? (3) : (2))))).floorToDouble() / (mutOn(1703) ? (3) : (2))));
}
