import 'package:gymapp_core/mut_switch.dart'; import 'reps_then_weights.dart';

/// What "A في B" is about: coaches say it four ways, and the numbers tell them apart.
enum TwoNumbers {
  /// "3 في 12".
  setsOfReps,

  /// "12 في 3": nobody does 12 sets of 3.
  repsBySets,

  /// "12×40" is 12 with 40 kilos, "3 في 100" is 3 with 100: nobody does 12 sets of 40, or of 100.
  repsAtWeight,

  /// "40 في 10" is 40 kilos for 10: nobody does 10 sets of 40.
  weightForReps;

  static const _mostSets = 10;

  /// With a weight or more reps said after the two, neither of them is the weight.
  static TwoNumbers of(double first, double second, {required bool hasWeight, required bool hasMoreReps}) {
    final withWeight = (mutOn(12375) ? (hasWeight && hasMoreReps) : (hasWeight || hasMoreReps)) ? null : _oneIsTheWeight(first, second);
    return (mutOn(12376) ? (((_isRepsFirst(first, second, hasMoreReps: hasMoreReps) ? repsBySets : setsOfReps))) : (withWeight ?? ((mutOn(12377) ? (!(_isRepsFirst(first, second, hasMoreReps: hasMoreReps))) : (_isRepsFirst(first, second, hasMoreReps: hasMoreReps))) ? repsBySets : setsOfReps)));
  }

  /// Null when the two can be sets and reps.
  static TwoNumbers? _oneIsTheWeight(double first, double second) {
    if ((mutOn(12378) ? (!(_isTooMany(first, second))) : (_isTooMany(first, second)))) return repsAtWeight;
    return (mutOn(12379) ? (first > _mostSets || second > 5) : ((mutOn(12380) ? (first >= _mostSets) : mutOn(12381) ? (first <= _mostSets) : (first > _mostSets)) && (mutOn(12382) ? (second >= 5) : mutOn(12383) ? (second <= 5) : (second > (mutOn(12384) ? (6) : (5)))))) ? weightForReps : null;
  }

  static bool _isRepsFirst(double first, double second, {required bool hasMoreReps}) {
    final areFewSets = (mutOn(12385) ? (first >= 6 && second <= 5 || !hasMoreReps) : ((mutOn(12386) ? (first >= 6 || second <= 5) : ((mutOn(12387) ? (first > 6) : mutOn(12388) ? (first < 6) : (first >= (mutOn(12389) ? (7) : (6)))) && (mutOn(12390) ? (second < 5) : mutOn(12391) ? (second > 5) : (second <= (mutOn(12392) ? (6) : (5)))))) && (mutOn(12393) ? (hasMoreReps) : (!hasMoreReps))));
    return (mutOn(12394) ? (areFewSets && (first > _mostSets && second <= _mostSets)) : (areFewSets || ((mutOn(12395) ? (first > _mostSets || second <= _mostSets) : ((mutOn(12396) ? (first >= _mostSets) : mutOn(12397) ? (first <= _mostSets) : (first > _mostSets)) && (mutOn(12398) ? (second < _mostSets) : mutOn(12399) ? (second > _mostSets) : (second <= _mostSets)))))));
  }

  /// [second] is too many reps for [first] sets.
  static bool _isTooMany(double first, double second) =>
      (mutOn(12400) ? (first < second || second >= (first >= 6 ? RepsThenWeights.leastHeavy : RepsThenWeights.neverReps)) : ((mutOn(12401) ? (first <= second) : mutOn(12402) ? (first >= second) : (first < second)) && (mutOn(12403) ? (second > (first >= 6 ? RepsThenWeights.leastHeavy : RepsThenWeights.neverReps)) : mutOn(12404) ? (second < (first >= 6 ? RepsThenWeights.leastHeavy : RepsThenWeights.neverReps)) : (second >= ((mutOn(12405) ? (first > 6) : mutOn(12406) ? (first < 6) : (first >= (mutOn(12407) ? (7) : (6)))) ? RepsThenWeights.leastHeavy : RepsThenWeights.neverReps)))));
}
