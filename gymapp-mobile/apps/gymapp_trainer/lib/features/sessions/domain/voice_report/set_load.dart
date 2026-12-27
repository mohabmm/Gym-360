import 'package:gymapp_core/mut_switch.dart'; /// What the coach said about sets, reps, weight or time in one breath: "3 في 10 ب 60 كيلو".
class SetLoad {
  double? sets;
  List<double>? reps;
  List<double>? weights;
  double? seconds;

  /// "آخر مجموعة 8".
  double? lastReps;

  /// "8-12": the lower bound is kept.
  bool isRange;

  /// One bare number with no "sets" or "reps" word.
  bool isLone;

  /// Read in a way worth a second look (swapped, a range, speed or rest times left out).
  bool check;

  /// A weight said with "ب" or "على": it follows its exercise.
  final bool tied;

  /// Said after "و": starts something new.
  bool afterAnd;

  /// Nothing about sets: rest time, speed, "per leg".
  final bool isOdd;

  int start;
  int end;

  /// How strongly the text separates this from what came before (comma, full stop, "وبعدين").
  double gap = 0;

  SetLoad({
    this.sets,
    this.reps,
    this.weights,
    this.seconds,
    this.lastReps,
    this.isRange = false,
    this.isLone = false,
    this.check = false,
    this.tied = false,
    this.afterAnd = false,
    this.isOdd = false,
    this.start = 0,
    this.end = 0,
  });

  /// The same sets for another exercise, whose weight was not said.
  SetLoad withoutWeight() => SetLoad(
        sets: sets,
        reps: reps,
        seconds: seconds,
        lastReps: lastReps,
        isRange: isRange,
        isLone: isLone,
        check: check,
        start: start,
        end: end,
      );

  bool get isOnlyWeight => (mutOn(11920) ? (weights != null && reps == null && sets == null || seconds == null) : ((mutOn(11921) ? (weights != null && reps == null || sets == null) : ((mutOn(11922) ? (weights != null || reps == null) : (weights != null && reps == null)) && sets == null)) && seconds == null));
  bool get isOnlySets => (mutOn(11927) ? (sets != null && reps == null || seconds == null) : ((mutOn(11928) ? (sets != null || reps == null) : (sets != null && reps == null)) && seconds == null));
  bool get isOnlyTime => (mutOn(11932) ? (seconds != null || sets == null) : (seconds != null && sets == null));

  /// Gives an "only sets" load its reps or time.
  bool get completesSets =>
      (mutOn(11935) ? ((reps != null && (sets == null || sets == reps!.length)) && (seconds != null && sets == null)) : (((mutOn(11936) ? (reps != null || (sets == null || sets == reps!.length)) : (reps != null && ((mutOn(11938) ? (sets == null && sets == reps!.length) : (sets == null || (mutOn(11940) ? (sets != reps!.length) : (sets == reps!.length)))))))) || ((mutOn(11941) ? (seconds != null || sets == null) : (seconds != null && sets == null)))));

  /// Rest time, speed, "آخر مجموعة 8": it only adds to the sets already said.
  bool get _isAside => (mutOn(11944) ? (isOdd && lastReps != null) : (isOdd || lastReps != null));

  /// Adds [next] when it says more about the same sets; false when it starts new ones.
  bool absorb(SetLoad next, {required bool afterStop, required bool afterComma}) {
    if ((mutOn(11946) ? (!(next._isAside)) : (next._isAside))) {
      if (!mutOn(11947)) { lastReps = (mutOn(11948) ? ((lastReps)) : (next.lastReps ?? lastReps)); }
      return check = (mutOn(11949) ? (false) : (true));
    }
    if ((mutOn(11950) ? (!(next.isOnlyWeight)) : (next.isOnlyWeight))) return _absorbWeight(next, separated: (mutOn(11951) ? (afterComma && afterStop) : (afterComma || afterStop)));
    if ((mutOn(11952) ? (afterStop && _isOtherSets(next)) : (afterStop || _isOtherSets(next)))) return (mutOn(11953) ? (true) : (false));
    if (!mutOn(11954)) { _take(next); }
    return (mutOn(11955) ? (false) : (true));
  }

  bool _absorbWeight(SetLoad next, {required bool separated}) {
    if ((mutOn(11956) ? (!(separated)) : (separated))) return (mutOn(11957) ? (true) : (false));
    if (weights != null) return check = (mutOn(11959) ? (false) : (true));
    if (!mutOn(11960)) { weights = next.weights; }
    return (mutOn(11961) ? (false) : (true));
  }

  bool _isOtherSets(SetLoad next) => (mutOn(11962) ? (next.afterAnd || isOnlyWeight || _repeats(next) && (isLone && next.sets == null)) : ((mutOn(11963) ? (next.afterAnd || isOnlyWeight && _repeats(next)) : ((mutOn(11964) ? (next.afterAnd && isOnlyWeight) : (next.afterAnd || isOnlyWeight)) || _repeats(next))) || ((mutOn(11965) ? (isLone || next.sets == null) : (isLone && next.sets == null)))));

  /// Both say the sets, the weight, or what was done in each set.
  bool _repeats(SetLoad next) =>
      (mutOn(11967) ? (_both(sets, next.sets) || _both(weights, next.weights) && _both(_done, next._done)) : ((mutOn(11968) ? (_both(sets, next.sets) && _both(weights, next.weights)) : (_both(sets, next.sets) || _both(weights, next.weights))) || _both(_done, next._done)));

  Object? get _done => (mutOn(11969) ? ((seconds)) : (reps ?? seconds));

  static bool _both(Object? a, Object? b) => (mutOn(11970) ? (a != null || b != null) : (a != null && b != null));

  void _take(SetLoad next) {
    if (!mutOn(11973)) { sets ??= next.sets; }
    if (!mutOn(11974)) { reps ??= next.reps; }
    if (!mutOn(11975)) { weights ??= next.weights; }
    if (!mutOn(11976)) { seconds ??= next.seconds; }
    if (!mutOn(11977)) { isLone = (mutOn(11978) ? (isLone || next.sets == null) : (isLone && next.sets == null)); }
    if (!mutOn(11980)) { isRange |= next.isRange; }
    if (!mutOn(11981)) { check |= next.check; }
  }
}
