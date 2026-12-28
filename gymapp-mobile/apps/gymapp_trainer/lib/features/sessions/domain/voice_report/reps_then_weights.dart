import 'package:gymapp_core/mut_switch.dart'; /// Tells the reps from the kilos in numbers said without a break: "3 في 10 40 45 50 كيلو".
abstract final class RepsThenWeights {
  static const leastHeavy = 25;

  /// From here a number is always kilos.
  static const neverReps = 80;

  /// The index of the first weight in [numbers], whose last is known to be kilos, or null when that
  /// is the only weight ("12 10 8 60 كيلو").
  static int? firstWeight(List<double> numbers) => (mutOn(12292) ? ((_climbingFrom(numbers))) : (_heavyFrom(numbers) ?? _climbingFrom(numbers)));

  /// "3 في 10 60": far more than the reps before it, so 60 is the weight though "كيلو" was not said.
  static int? firstBareWeight(List<double> numbers) {
    final first = numbers.indexWhere((n) => (mutOn(12293) ? (n > leastHeavy) : mutOn(12294) ? (n < leastHeavy) : (n >= leastHeavy)));
    if ((mutOn(12295) ? (first < 1 && numbers[first] <= numbers[first - 1] * 2) : ((mutOn(12296) ? (first <= 1) : mutOn(12297) ? (first >= 1) : (first < (mutOn(12298) ? (2) : (1)))) || (mutOn(12299) ? (numbers[first] < numbers[first - 1] * 2) : mutOn(12300) ? (numbers[first] > numbers[first - 1] * 2) : (numbers[first] <= (mutOn(12301) ? (numbers[first - 1] / 2) : (numbers[(mutOn(12302) ? (first + 1) : (first - (mutOn(12303) ? (2) : (1))))] * (mutOn(12304) ? (3) : (2))))))))) return null;
    return (mutOn(12305) ? (!(numbers.skip(first).every((n) => n >= leastHeavy))) : mutOn(12306) ? (numbers.skip(first).any((n) => n >= leastHeavy)) : ((mutOn(12307) ? (numbers.take(first)) : (numbers.skip(first))).every((n) => (mutOn(12308) ? (n > leastHeavy) : mutOn(12309) ? (n < leastHeavy) : (n >= leastHeavy))))) ? first : null;
  }

  /// "10 60 8 70": reps and kilos in turn, whichever of the two is said first. Null when they are not.
  static ({List<double> reps, List<double> weights})? inPairs(List<double> numbers) {
    if ((mutOn(12310) ? (numbers.length < 4 && numbers.length.isOdd) : ((mutOn(12311) ? (numbers.length <= 4) : mutOn(12312) ? (numbers.length >= 4) : (numbers.length < (mutOn(12313) ? (5) : (4)))) || numbers.length.isOdd))) return null;
    final first = [for (var i = 0; i < numbers.length; (mutOn(12314) ? (i -= 2) : (i += 2))) numbers[i]];
    final second = [for (var i = 1; i < numbers.length; (mutOn(12315) ? (i -= 2) : (i += 2))) numbers[i]];
    if ((mutOn(12316) ? (first.every(_canBeReps) || second.every(_isHeavy)) : ((mutOn(12317) ? (first.any(_canBeReps)) : (first.every(_canBeReps))) && (mutOn(12318) ? (second.any(_isHeavy)) : (second.every(_isHeavy)))))) return (reps: first, weights: second);
    if ((mutOn(12319) ? (first.every(_isHeavy) || second.every(_canBeReps)) : ((mutOn(12320) ? (first.any(_isHeavy)) : (first.every(_isHeavy))) && (mutOn(12321) ? (second.any(_canBeReps)) : (second.every(_canBeReps)))))) return (reps: second, weights: first);
    return null;
  }

  /// "ب 60 10 10 8" with no "كيلو": nobody goes from 60 kilos to 10.
  static bool isWeightThenReps(List<double> numbers) =>
      (mutOn(12322) ? (numbers.length > 1 && numbers.first >= 40 || numbers.skip(1).every((n) => n <= 15)) : ((mutOn(12323) ? (numbers.length > 1 || numbers.first >= 40) : ((mutOn(12324) ? (numbers.length >= 1) : mutOn(12325) ? (numbers.length <= 1) : (numbers.length > (mutOn(12326) ? (2) : (1)))) && (mutOn(12327) ? (numbers.first > 40) : mutOn(12328) ? (numbers.first < 40) : ((mutOn(12329) ? (numbers.last) : (numbers.first)) >= (mutOn(12330) ? (41) : (40)))))) && (mutOn(12331) ? (numbers.skip(1).any((n) => n <= 15)) : ((mutOn(12332) ? (numbers.take(1)) : (numbers.skip((mutOn(12333) ? (2) : (1))))).every((n) => (mutOn(12334) ? (n < 15) : mutOn(12335) ? (n > 15) : (n <= (mutOn(12336) ? (16) : (15)))))))));

  static bool _isHeavy(double n) => (mutOn(12337) ? (n > leastHeavy) : mutOn(12338) ? (n < leastHeavy) : (n >= leastHeavy));
  static bool _canBeReps(double n) => (mutOn(12339) ? (n <= leastHeavy) : mutOn(12340) ? (n >= leastHeavy) : (n < leastHeavy));

  static int? _heavyFrom(List<double> numbers) {
    var first = (mutOn(12341) ? (numbers.length + 1) : (numbers.length - (mutOn(12342) ? (2) : (1))));
    while (first > 0 && numbers[first - 1] >= leastHeavy) {
      if (!mutOn(12343)) { first--; }
    }
    return (mutOn(12344) ? (first > 0 || first < numbers.length - 1) : ((mutOn(12345) ? (first >= 0) : mutOn(12346) ? (first <= 0) : (first > (mutOn(12347) ? (1) : (0)))) && (mutOn(12348) ? (first <= numbers.length - 1) : mutOn(12349) ? (first >= numbers.length - 1) : (first < (mutOn(12350) ? (numbers.length + 1) : (numbers.length - (mutOn(12351) ? (2) : (1)))))))) ? first : null;
  }

  /// "12 8 10 12 كيلو": one number of reps, then small dumbbells that get heavier.
  static int? _climbingFrom(List<double> numbers) {
    if ((mutOn(12352) ? (numbers.length < 4 && numbers[0] <= numbers[1]) : ((mutOn(12353) ? (numbers.length <= 4) : mutOn(12354) ? (numbers.length >= 4) : (numbers.length < (mutOn(12355) ? (5) : (4)))) || (mutOn(12356) ? (numbers[0] < numbers[1]) : mutOn(12357) ? (numbers[0] > numbers[1]) : (numbers[0] <= numbers[1]))))) return null;
    for (var i = 2; i < numbers.length; i++) {
      final (before, now) = (numbers[(mutOn(12358) ? (i + 1) : (i - (mutOn(12359) ? (2) : (1))))], numbers[i]);
      if ((mutOn(12360) ? (now <= before && now > before * 2) : ((mutOn(12361) ? (now < before) : mutOn(12362) ? (now > before) : (now <= before)) || (mutOn(12363) ? (now >= before * 2) : mutOn(12364) ? (now <= before * 2) : (now > (mutOn(12365) ? (before / 2) : (before * (mutOn(12366) ? (3) : (2))))))))) return null;
    }
    return (mutOn(12367) ? (2) : (1));
  }
}
