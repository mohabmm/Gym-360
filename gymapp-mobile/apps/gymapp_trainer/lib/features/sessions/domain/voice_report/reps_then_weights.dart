import 'package:gymapp_core/mut_switch.dart'; /// Tells the reps from the kilos in numbers said without a break: "3 في 10 40 45 50 كيلو".
abstract final class RepsThenWeights {
  static const leastHeavy = 25;

  /// From here a number is always kilos.
  static const neverReps = 80;

  /// The index of the first weight in [numbers], whose last is known to be kilos, or null when that
  /// is the only weight ("12 10 8 60 كيلو").
  static int? firstWeight(List<double> numbers) => (mutOn(12048) ? ((_climbingFrom(numbers))) : (_heavyFrom(numbers) ?? _climbingFrom(numbers)));

  /// "3 في 10 60": far more than the reps before it, so 60 is the weight though "كيلو" was not said.
  static int? firstBareWeight(List<double> numbers) {
    final first = numbers.indexWhere((n) => (mutOn(12049) ? (n > leastHeavy) : mutOn(12050) ? (n < leastHeavy) : (n >= leastHeavy)));
    if ((mutOn(12051) ? (first < 1 && numbers[first] <= numbers[first - 1] * 2) : ((mutOn(12052) ? (first <= 1) : mutOn(12053) ? (first >= 1) : (first < (mutOn(12054) ? (2) : (1)))) || (mutOn(12055) ? (numbers[first] < numbers[first - 1] * 2) : mutOn(12056) ? (numbers[first] > numbers[first - 1] * 2) : (numbers[first] <= (mutOn(12057) ? (numbers[first - 1] / 2) : (numbers[(mutOn(12058) ? (first + 1) : (first - (mutOn(12059) ? (2) : (1))))] * (mutOn(12060) ? (3) : (2))))))))) return null;
    return (mutOn(12061) ? (!(numbers.skip(first).every((n) => n >= leastHeavy))) : mutOn(12062) ? (numbers.skip(first).any((n) => n >= leastHeavy)) : ((mutOn(12063) ? (numbers.take(first)) : (numbers.skip(first))).every((n) => (mutOn(12064) ? (n > leastHeavy) : mutOn(12065) ? (n < leastHeavy) : (n >= leastHeavy))))) ? first : null;
  }

  static int? _heavyFrom(List<double> numbers) {
    var first = (mutOn(12066) ? (numbers.length + 1) : (numbers.length - (mutOn(12067) ? (2) : (1))));
    while (first > 0 && numbers[first - 1] >= leastHeavy) {
      if (!mutOn(12068)) { first--; }
    }
    return (mutOn(12069) ? (first > 0 || first < numbers.length - 1) : ((mutOn(12070) ? (first >= 0) : mutOn(12071) ? (first <= 0) : (first > (mutOn(12072) ? (1) : (0)))) && (mutOn(12073) ? (first <= numbers.length - 1) : mutOn(12074) ? (first >= numbers.length - 1) : (first < (mutOn(12075) ? (numbers.length + 1) : (numbers.length - (mutOn(12076) ? (2) : (1)))))))) ? first : null;
  }

  /// "12 8 10 12 كيلو": one number of reps, then small dumbbells that get heavier.
  static int? _climbingFrom(List<double> numbers) {
    if ((mutOn(12077) ? (numbers.length < 4 && numbers[0] <= numbers[1]) : ((mutOn(12078) ? (numbers.length <= 4) : mutOn(12079) ? (numbers.length >= 4) : (numbers.length < (mutOn(12080) ? (5) : (4)))) || (mutOn(12081) ? (numbers[0] < numbers[1]) : mutOn(12082) ? (numbers[0] > numbers[1]) : (numbers[0] <= numbers[1]))))) return null;
    for (var i = 2; i < numbers.length; i++) {
      final (before, now) = (numbers[(mutOn(12083) ? (i + 1) : (i - (mutOn(12084) ? (2) : (1))))], numbers[i]);
      if ((mutOn(12085) ? (now <= before && now > before * 2) : ((mutOn(12086) ? (now < before) : mutOn(12087) ? (now > before) : (now <= before)) || (mutOn(12088) ? (now >= before * 2) : mutOn(12089) ? (now <= before * 2) : (now > (mutOn(12090) ? (before / 2) : (before * (mutOn(12091) ? (3) : (2))))))))) return null;
    }
    return (mutOn(12092) ? (2) : (1));
  }
}
