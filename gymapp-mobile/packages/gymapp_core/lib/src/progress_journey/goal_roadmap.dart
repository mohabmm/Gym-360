import 'dart:math' as math;

import '../utils/extensions.dart';
import 'progress_journey.dart';
import 'progress_journey_model.dart';

/// The stretches of a roadmap: for a member still trying, week 1 is the trial; then foundation → main work → final shape.
enum RoadmapPhase { trial, foundation, main, finish }

/// One phase over weeks [startWeek]..[endWeek] (1-based, inclusive).
class RoadmapPhaseSpan {
  final RoadmapPhase phase;
  final int startWeek;
  final int endWeek;

  const RoadmapPhaseSpan(this.phase, this.startWeek, this.endWeek);

  int get weeks => endWeek - startWeek + 1;
}

/// The expected change by the event date, in kg (positive). [fromCoach] = the coach set it;
/// otherwise it is the app's safe automatic estimate. [isGain] = muscle gain (weight up).
class ExpectedResult {
  final double minKg;
  final double maxKg;
  final bool fromCoach;
  final bool isGain;

  /// The day the coach said it and the date it is for, as they were then.
  final DateTime? saidOn;
  final DateTime? forDate;

  const ExpectedResult({
    required this.minKg,
    required this.maxKg,
    required this.fromCoach,
    this.isGain = false,
    this.saidOn,
    this.forDate,
  });

  /// The coach's range with the goal and date it was given for; null when they gave none.
  static ExpectedResult? ofCoach(ProgressGoalModel goal) => goal.hasCoachRange
      ? ExpectedResult(
          minKg: goal.expectedMinKg!,
          maxKg: goal.expectedMaxKg!,
          fromCoach: true,
          isGain: (goal.expectedForGoal ?? goal.goal) == ProgressGoalType.buildMuscle,
          saidOn: goal.expectedSetAt,
          forDate: goal.expectedForDate,
        )
      : null;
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

  /// Days to the event; 0 on the day itself.
  final int? daysLeft;
  final List<RoadmapPhaseSpan> phases;
  final ExpectedResult? expected;

  /// What the coach expected of the goal or date the member had before changing it.
  final ExpectedResult? beforeTheChange;

  const GoalRoadmap({
    required this.eventType,
    required this.eventDate,
    this.eventLabel,
    required this.weeksLeft,
    this.daysLeft,
    required this.phases,
    this.expected,
    this.beforeTheChange,
  });

  /// The event is today: a day to enjoy, not to be told what is still to lose.
  bool get isToday => daysLeft == 0;

  /// Null until the member has a goal with an event date, and again once that day has passed.
  /// [trial]: they have no paid package yet, so the first week is the trial.
  static GoalRoadmap? of(ProgressJourney journey, DateTime now, {bool trial = true}) {
    final goal = journey.goal;
    if (goal == null || !goal.hasEvent) return null;
    final days = goal.eventDate!.calendarDaysSince(now);
    if (days < 0) return null;
    final weeks = weeksUntil(goal.eventDate!, now);
    return GoalRoadmap(
      eventType: goal.eventType!,
      eventDate: goal.eventDate!,
      eventLabel: goal.eventLabel,
      weeksLeft: weeks,
      daysLeft: days,
      phases: days == 0 ? const [] : phasesFor(weeks, trial: trial),
      expected: days == 0 ? null : expectedFor(goal, journey.currentWeight, weeks),
      beforeTheChange: days == 0 || goal.coachRangeFits ? null : ExpectedResult.ofCoach(goal),
    );
  }

  /// Whole weeks to the event, rounded up; at least 1 (the event is this week).
  static int weeksUntil(DateTime eventDate, DateTime now) {
    return math.max(1, (eventDate.calendarDaysSince(now) / 7).ceil());
  }

  /// Week 1 = trial, unless it is behind them; the rest split 25 / 45 / 30 % into foundation, main and finish. Empty phases are dropped.
  static List<RoadmapPhaseSpan> phasesFor(int weeks, {bool trial = true}) {
    final rest = trial ? weeks - 1 : weeks;
    final foundation = rest >= 3 ? math.max(1, (rest * 0.25).round()) : 0;
    final main = rest >= 3 ? math.max(1, (rest * 0.45).round()) : 0;
    final finish = rest - foundation - main;
    final spans = <RoadmapPhaseSpan>[if (trial) const RoadmapPhaseSpan(RoadmapPhase.trial, 1, 1)];
    var start = trial ? 2 : 1;
    for (final (phase, length) in [
      (RoadmapPhase.foundation, foundation),
      (RoadmapPhase.main, main),
      (RoadmapPhase.finish, finish),
    ]) {
      if (length <= 0) continue;
      spans.add(RoadmapPhaseSpan(phase, start, start + length - 1));
      start += length;
    }
    return spans;
  }

  /// The coach's range while it is about this goal and date; otherwise a safe automatic estimate capped at the distance to
  /// the target weight. Null for general fitness or when the target is already reached.
  static ExpectedResult? expectedFor(ProgressGoalModel goal, double? currentKg, int weeks) {
    final gain = goal.goal == ProgressGoalType.buildMuscle;
    if (goal.coachRangeFits) return ExpectedResult.ofCoach(goal);
    final rate = switch (goal.goal) {
      ProgressGoalType.loseFat => lossPerWeek,
      ProgressGoalType.buildMuscle => gainPerWeek,
      ProgressGoalType.generalFitness => null,
    };
    if (rate == null) return null;

    final cap = distanceToTarget(goal, currentKg);
    if (cap != null && cap <= 0) return null;
    double clamp(double kg) => _half(cap == null ? kg : math.min(kg, cap));
    final min = clamp(rate.min * weeks);
    final max = clamp(rate.max * weeks);
    if (max <= 0) return null;
    return ExpectedResult(minKg: math.max(0.5, math.min(min, max)), maxKg: max, fromCoach: false, isGain: gain);
  }

  /// Kilos still to lose, or to gain for a muscle goal; zero or less once the target is reached.
  static double? distanceToTarget(ProgressGoalModel goal, double? currentKg) {
    final target = goal.realTarget;
    if (target == null || currentKg == null) return null;
    return goal.goal == ProgressGoalType.buildMuscle ? target - currentKg : currentKg - target;
  }

  /// Rounds down to the nearest half kilo, so the estimate never over-promises.
  static double _half(double kg) => (kg * 2).floorToDouble() / 2;
}
