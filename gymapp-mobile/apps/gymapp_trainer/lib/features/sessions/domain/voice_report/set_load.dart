/// What the coach said about sets, reps, weight or time in one breath: "3 في 10 ب 60 كيلو".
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

  bool get isOnlyWeight => weights != null && reps == null && sets == null && seconds == null;
  bool get isOnlySets => sets != null && reps == null && seconds == null;
  bool get isOnlyTime => seconds != null && sets == null;

  /// Gives an "only sets" load its reps or time.
  bool get completesSets =>
      (reps != null && (sets == null || sets == reps!.length)) || (seconds != null && sets == null);

  /// Rest time, speed, "آخر مجموعة 8": it only adds to the sets already said.
  bool get _isAside => isOdd || lastReps != null;

  /// Adds [next] when it says more about the same sets; false when it starts new ones.
  bool absorb(SetLoad next, {required bool afterStop, required bool afterComma}) {
    if (next._isAside) {
      lastReps = next.lastReps ?? lastReps;
      return check = true;
    }
    if (next.isOnlyWeight) return _absorbWeight(next, separated: afterComma || afterStop);
    if (afterStop || _isOtherSets(next)) return false;
    _take(next);
    return true;
  }

  bool _absorbWeight(SetLoad next, {required bool separated}) {
    if (separated) return false;
    if (weights != null) return check = true;
    weights = next.weights;
    return true;
  }

  bool _isOtherSets(SetLoad next) => next.afterAnd || isOnlyWeight || _repeats(next) || (isLone && next.sets == null);

  /// Both say the sets, the weight, or what was done in each set.
  bool _repeats(SetLoad next) =>
      _both(sets, next.sets) || _both(weights, next.weights) || _both(_done, next._done);

  Object? get _done => reps ?? seconds;

  static bool _both(Object? a, Object? b) => a != null && b != null;

  void _take(SetLoad next) {
    sets ??= next.sets;
    reps ??= next.reps;
    weights ??= next.weights;
    seconds ??= next.seconds;
    isLone = isLone && next.sets == null;
    isRange |= next.isRange;
    check |= next.check;
  }
}
