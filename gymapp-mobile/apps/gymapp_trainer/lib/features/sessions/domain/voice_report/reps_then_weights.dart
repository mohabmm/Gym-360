/// Tells the reps from the kilos in numbers said without a break: "3 في 10 40 45 50 كيلو".
abstract final class RepsThenWeights {
  static const leastHeavy = 25;

  /// From here a number is always kilos.
  static const neverReps = 80;

  /// The index of the first weight in [numbers], whose last is known to be kilos, or null when that
  /// is the only weight ("12 10 8 60 كيلو").
  static int? firstWeight(List<double> numbers) => _heavyFrom(numbers) ?? _climbingFrom(numbers);

  /// "3 في 10 60": far more than the reps before it, so 60 is the weight though "كيلو" was not said.
  static int? firstBareWeight(List<double> numbers) {
    final first = numbers.indexWhere((n) => n >= leastHeavy);
    if (first < 1 || numbers[first] <= numbers[first - 1] * 2) return null;
    return numbers.skip(first).every((n) => n >= leastHeavy) ? first : null;
  }

  /// "10 60 8 70": reps and kilos in turn, whichever of the two is said first. Null when they are not.
  static ({List<double> reps, List<double> weights})? inPairs(List<double> numbers) {
    if (numbers.length < 4 || numbers.length.isOdd) return null;
    final first = [for (var i = 0; i < numbers.length; i += 2) numbers[i]];
    final second = [for (var i = 1; i < numbers.length; i += 2) numbers[i]];
    if (first.every(_canBeReps) && second.every(_isHeavy)) return (reps: first, weights: second);
    if (first.every(_isHeavy) && second.every(_canBeReps)) return (reps: second, weights: first);
    return null;
  }

  /// "ب 60 10 10 8" with no "كيلو": nobody goes from 60 kilos to 10.
  static bool isWeightThenReps(List<double> numbers) =>
      numbers.length > 1 && numbers.first >= 40 && numbers.skip(1).every((n) => n <= 15);

  static bool _isHeavy(double n) => n >= leastHeavy;
  static bool _canBeReps(double n) => n < leastHeavy;

  static int? _heavyFrom(List<double> numbers) {
    var first = numbers.length - 1;
    while (first > 0 && numbers[first - 1] >= leastHeavy) {
      first--;
    }
    return first > 0 && first < numbers.length - 1 ? first : null;
  }

  /// "12 8 10 12 كيلو": one number of reps, then small dumbbells that get heavier.
  static int? _climbingFrom(List<double> numbers) {
    if (numbers.length < 4 || numbers[0] <= numbers[1]) return null;
    for (var i = 2; i < numbers.length; i++) {
      final (before, now) = (numbers[i - 1], numbers[i]);
      if (now <= before || now > before * 2) return null;
    }
    return 1;
  }
}
