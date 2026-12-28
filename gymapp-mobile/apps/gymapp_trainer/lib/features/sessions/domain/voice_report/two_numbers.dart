import 'package:gymapp_core/mut_switch.dart'; import 'reps_then_weights.dart';

/// What "A في B" is about: coaches say it four ways, and the numbers tell them apart.
enum TwoNumbers {
  /// "3 في 12".
  setsOfReps,

  /// "12 في 3": nobody does 12 sets of 3.
  repsBySets,

  /// "12×40" is 12 with 40 kilos, "3 في 100" is 3 with 100: nobody does 12 sets of 40, or of 100.
  repsAtWeight,

  /// "40 في 10" is 40 kilos for 10, "100 في 5" is 100 for 5: nobody does 10 sets of 40, or 5 of 100.
  weightForReps;

  static const _mostSets = 10;

  /// With a weight or more reps said after the two, neither of them is the weight.
  static TwoNumbers of(double first, double second, {required bool hasWeight, required bool hasMoreReps}) {
    final withWeight = (mutOn(12698) ? (hasWeight && hasMoreReps) : (hasWeight || hasMoreReps)) ? null : _oneIsTheWeight(first, second);
    return (mutOn(12699) ? (((_isRepsFirst(first, second, hasMoreReps: hasMoreReps) ? repsBySets : setsOfReps))) : (withWeight ?? ((mutOn(12700) ? (!(_isRepsFirst(first, second, hasMoreReps: hasMoreReps))) : (_isRepsFirst(first, second, hasMoreReps: hasMoreReps))) ? repsBySets : setsOfReps)));
  }

  /// Null when the two can be sets and reps.
  static TwoNumbers? _oneIsTheWeight(double first, double second) {
    if ((mutOn(12701) ? (!(_isTooMany(first, second))) : (_isTooMany(first, second)))) return repsAtWeight;
    return (mutOn(12702) ? (first > _mostSets || (second > 5 || first >= RepsThenWeights.neverReps)) : ((mutOn(12703) ? (first >= _mostSets) : mutOn(12704) ? (first <= _mostSets) : (first > _mostSets)) && ((mutOn(12705) ? (second > 5 && first >= RepsThenWeights.neverReps) : ((mutOn(12706) ? (second >= 5) : mutOn(12707) ? (second <= 5) : (second > (mutOn(12708) ? (6) : (5)))) || (mutOn(12709) ? (first > RepsThenWeights.neverReps) : mutOn(12710) ? (first < RepsThenWeights.neverReps) : (first >= RepsThenWeights.neverReps))))))) ? weightForReps : null;
  }

  static bool _isRepsFirst(double first, double second, {required bool hasMoreReps}) {
    final areFewSets = (mutOn(12711) ? (first >= 6 && second <= 5 || !hasMoreReps) : ((mutOn(12712) ? (first >= 6 || second <= 5) : ((mutOn(12713) ? (first > 6) : mutOn(12714) ? (first < 6) : (first >= (mutOn(12715) ? (7) : (6)))) && (mutOn(12716) ? (second < 5) : mutOn(12717) ? (second > 5) : (second <= (mutOn(12718) ? (6) : (5)))))) && (mutOn(12719) ? (hasMoreReps) : (!hasMoreReps))));
    return (mutOn(12720) ? (areFewSets && (first > _mostSets && second <= _mostSets)) : (areFewSets || ((mutOn(12721) ? (first > _mostSets || second <= _mostSets) : ((mutOn(12722) ? (first >= _mostSets) : mutOn(12723) ? (first <= _mostSets) : (first > _mostSets)) && (mutOn(12724) ? (second < _mostSets) : mutOn(12725) ? (second > _mostSets) : (second <= _mostSets)))))));
  }

  /// [second] is too many reps for [first] sets.
  static bool _isTooMany(double first, double second) =>
      (mutOn(12726) ? (first < second || second >= (first >= 6 ? RepsThenWeights.leastHeavy : RepsThenWeights.neverReps)) : ((mutOn(12727) ? (first <= second) : mutOn(12728) ? (first >= second) : (first < second)) && (mutOn(12729) ? (second > (first >= 6 ? RepsThenWeights.leastHeavy : RepsThenWeights.neverReps)) : mutOn(12730) ? (second < (first >= 6 ? RepsThenWeights.leastHeavy : RepsThenWeights.neverReps)) : (second >= ((mutOn(12731) ? (first > 6) : mutOn(12732) ? (first < 6) : (first >= (mutOn(12733) ? (7) : (6)))) ? RepsThenWeights.leastHeavy : RepsThenWeights.neverReps)))));
}
