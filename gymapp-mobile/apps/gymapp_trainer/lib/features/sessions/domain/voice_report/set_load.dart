import 'package:gymapp_core/mut_switch.dart'; /// Whether the reps after "4 مجموعات" are those of its first set, the other sets still to come.
enum SetBySet {
  /// "4 في 12", "4 مجموعات كل مجموعة 12": all the sets.
  no,

  /// "4 مجموعات 12 على 40 و10 على 50": only if more sets follow the same way.
  maybe,

  /// "4 مجموعات، أول مجموعة 12 …".
  yes;

  static SetBySet of({required bool afterOrdinal, required bool forEach}) {
    if ((mutOn(12398) ? (!(afterOrdinal)) : (afterOrdinal))) return yes;
    return (mutOn(12399) ? (!(forEach)) : (forEach)) ? no : maybe;
  }
}

/// What the coach said about sets, reps, weight or time in one breath: "3 في 10 ب 60 كيلو".
class SetLoad {
  double? sets;
  List<double>? reps;
  List<double>? weights;
  double? seconds;

  /// "آخر مجموعة 8".
  double? lastReps;

  /// "آخر مجموعة ب 70".
  double? lastWeight;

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

  /// Its weight is said with it or right after it: "10 على 50".
  bool isWeighted;

  /// "10 عدات" between two marks: no name follows that it could belong to.
  bool isWholeClause = false;

  /// Nothing about sets: rest time, speed, "per leg".
  final bool isOdd;

  final SetBySet setBySet;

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
    this.lastWeight,
    this.isRange = false,
    this.isLone = false,
    this.check = false,
    this.tied = false,
    this.afterAnd = false,
    this.isOdd = false,
    this.isWeighted = false,
    this.setBySet = SetBySet.no,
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

  bool get isOnlyWeight => (mutOn(12400) ? (weights != null && reps == null && sets == null || seconds == null) : ((mutOn(12401) ? (weights != null && reps == null || sets == null) : ((mutOn(12402) ? (weights != null || reps == null) : (weights != null && reps == null)) && sets == null)) && seconds == null));
  bool get isOnlySets => (mutOn(12407) ? (sets != null && reps == null || seconds == null) : ((mutOn(12408) ? (sets != null || reps == null) : (sets != null && reps == null)) && seconds == null));
  bool get isOnlyTime => (mutOn(12412) ? (seconds != null || sets == null) : (seconds != null && sets == null));

  /// Gives an "only sets" load its reps or time.
  bool get completesSets =>
      (mutOn(12415) ? ((reps != null && (sets == null || sets == reps!.length)) && (seconds != null && sets == null)) : (((mutOn(12416) ? (reps != null || (sets == null || sets == reps!.length)) : (reps != null && ((mutOn(12418) ? (sets == null && sets == reps!.length) : (sets == null || (mutOn(12420) ? (sets != reps!.length) : (sets == reps!.length)))))))) || ((mutOn(12421) ? (seconds != null || sets == null) : (seconds != null && sets == null)))));

  /// Rest time, speed, "آخر مجموعة 8": it only adds to the sets already said.
  bool get isLastSet => (mutOn(12424) ? (lastReps != null && lastWeight != null) : (lastReps != null || lastWeight != null));

  bool get _isAside => (mutOn(12427) ? (isOdd && isLastSet) : (isOdd || isLastSet));

  /// Adds [next] when it says more about the same sets; false when it starts new ones.
  bool absorb(SetLoad next, {required bool afterStop, required bool afterComma}) {
    if ((mutOn(12428) ? (!(next._isAside)) : (next._isAside))) {
      if (!mutOn(12429)) { lastReps = (mutOn(12430) ? ((lastReps)) : (next.lastReps ?? lastReps)); }
      if (!mutOn(12431)) { lastWeight = (mutOn(12432) ? ((lastWeight)) : (next.lastWeight ?? lastWeight)); }
      return check = (mutOn(12433) ? (false) : (true));
    }
    if ((mutOn(12434) ? (!(next.isOnlyWeight)) : (next.isOnlyWeight))) return _absorbWeight(next, separated: (mutOn(12435) ? (afterComma && afterStop) : (afterComma || afterStop)));
    if ((mutOn(12436) ? (!(_isNextSet(next, afterStop: afterStop, afterComma: afterComma))) : (_isNextSet(next, afterStop: afterStop, afterComma: afterComma)))) return _addSet(next);
    if ((mutOn(12437) ? (afterStop && _isOtherSets(next)) : (afterStop || _isOtherSets(next)))) return (mutOn(12438) ? (true) : (false));
    if (!mutOn(12439)) { _take(next); }
    return (mutOn(12440) ? (false) : (true));
  }

  /// "… وتاني مجموعة 10 على 50" after "4 مجموعات أول مجموعة 12 على 40".
  bool _isNextSet(SetLoad next, {required bool afterStop, required bool afterComma}) {
    final (sets, reps) = (this.sets, this.reps);
    if (sets == null || reps == null || (mutOn(12446) ? (next._isOneSet) : (!next._isOneSet)) || reps.length >= sets) return (mutOn(12449) ? (true) : (false));
    if ((mutOn(12450) ? (setBySet == SetBySet.maybe) : (setBySet != SetBySet.maybe))) return (mutOn(12451) ? (setBySet != SetBySet.yes) : (setBySet == SetBySet.yes));
    // "12 ب 40، 10 ب 50" and "12 عدة 40 كيلو 10 عدات 50 كيلو" need no "و" between the sets.
    if ((mutOn(12452) ? (!(afterStop)) : (afterStop))) return (mutOn(12453) ? (true) : (false));
    return (mutOn(12454) ? (!(afterComma)) : (afterComma)) ? next.isWholeClause || (weights != null && next.isWeighted) : next.afterAnd || weights != null;
  }

  bool get _isOneSet => (mutOn(12460) ? (sets == null && seconds == null || reps?.length == 1) : ((mutOn(12461) ? (sets == null || seconds == null) : (sets == null && seconds == null)) && (mutOn(12464) ? (reps?.length != 1) : (reps?.length == (mutOn(12465) ? (2) : (1))))));

  bool _addSet(SetLoad next) {
    if (!mutOn(12466)) { reps = [...reps!, ...next.reps!]; }
    if (!mutOn(12467)) { weights = next.weights == null ? weights : [...?weights, ...next.weights!]; }
    return check = (mutOn(12469) ? (false) : (true));
  }

  bool _absorbWeight(SetLoad next, {required bool separated}) {
    if ((mutOn(12470) ? (!(separated)) : (separated))) return (mutOn(12471) ? (true) : (false));
    // "3 في 10 ب 60 وآخر مجموعة 8 ب 70": the 70 is the last set's.
    if ((mutOn(12472) ? (lastReps != null || weights != null) : (lastReps != null && weights != null))) {
      if (!mutOn(12475)) { lastWeight = (mutOn(12476) ? (next.weights!.last) : (next.weights!.first)); }
      return check = (mutOn(12477) ? (false) : (true));
    }
    if (!mutOn(12478)) { check |= (mutOn(12479) ? (weights != null && next.check) : (weights != null || next.check)); }
    if (!mutOn(12481)) { weights = [...?weights, ...next.weights!]; }
    return (mutOn(12482) ? (false) : (true));
  }

  bool _isOtherSets(SetLoad next) => (mutOn(12483) ? (next.afterAnd || isOnlyWeight || _repeats(next) && (isLone && next.sets == null)) : ((mutOn(12484) ? (next.afterAnd || isOnlyWeight && _repeats(next)) : ((mutOn(12485) ? (next.afterAnd && isOnlyWeight) : (next.afterAnd || isOnlyWeight)) || _repeats(next))) || ((mutOn(12486) ? (isLone || next.sets == null) : (isLone && next.sets == null)))));

  /// Both say the sets, the weight, or what was done in each set.
  bool _repeats(SetLoad next) =>
      (mutOn(12488) ? (_both(sets, next.sets) || _both(weights, next.weights) && _both(_done, next._done)) : ((mutOn(12489) ? (_both(sets, next.sets) && _both(weights, next.weights)) : (_both(sets, next.sets) || _both(weights, next.weights))) || _both(_done, next._done)));

  Object? get _done => (mutOn(12490) ? ((seconds)) : (reps ?? seconds));

  static bool _both(Object? a, Object? b) => (mutOn(12491) ? (a != null || b != null) : (a != null && b != null));

  void _take(SetLoad next) {
    if (!mutOn(12494)) { sets ??= next.sets; }
    if (!mutOn(12495)) { reps ??= next.reps; }
    if (!mutOn(12496)) { weights ??= next.weights; }
    if (!mutOn(12497)) { seconds ??= next.seconds; }
    if (!mutOn(12498)) { isLone = (mutOn(12499) ? (isLone || next.sets == null) : (isLone && next.sets == null)); }
    if (!mutOn(12501)) { isRange |= next.isRange; }
    if (!mutOn(12502)) { check |= next.check; }
  }
}
