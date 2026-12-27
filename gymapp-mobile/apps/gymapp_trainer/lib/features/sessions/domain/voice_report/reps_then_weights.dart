/// Tells the reps from the kilos in numbers said without a break: "3 في 10 40 45 50 كيلو".
abstract final class RepsThenWeights {
  static const leastHeavy = 25;

  /// The index of the first weight in [numbers], whose last is known to be kilos, or null when that
  /// is the only weight ("12 10 8 60 كيلو").
  static int? firstWeight(List<double> numbers) => _heavyFrom(numbers) ?? _climbingFrom(numbers);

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
