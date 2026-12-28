import 'reps_then_weights.dart';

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
    final withWeight = hasWeight || hasMoreReps ? null : _oneIsTheWeight(first, second);
    return withWeight ?? (_isRepsFirst(first, second, hasMoreReps: hasMoreReps) ? repsBySets : setsOfReps);
  }

  /// Null when the two can be sets and reps.
  static TwoNumbers? _oneIsTheWeight(double first, double second) {
    if (_isTooMany(first, second)) return repsAtWeight;
    return first > _mostSets && (second > 5 || first >= RepsThenWeights.neverReps) ? weightForReps : null;
  }

  static bool _isRepsFirst(double first, double second, {required bool hasMoreReps}) {
    final areFewSets = first >= 6 && second <= 5 && !hasMoreReps;
    return areFewSets || (first > _mostSets && second <= _mostSets);
  }

  /// [second] is too many reps for [first] sets.
  static bool _isTooMany(double first, double second) =>
      first < second && second >= (first >= 6 ? RepsThenWeights.leastHeavy : RepsThenWeights.neverReps);
}
