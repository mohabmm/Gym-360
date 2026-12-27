import 'package:gymapp_core/mut_switch.dart'; /// Whether the reps after "4 مجموعات" are those of its first set, the other sets still to come.
enum SetBySet {
  /// "4 في 12", "4 مجموعات كل مجموعة 12": all the sets.
  no,

  /// "4 مجموعات 12 على 40 و10 على 50": only if more sets follow the same way.
  maybe,

  /// "4 مجموعات، أول مجموعة 12 …".
  yes;

  static SetBySet of({required bool afterOrdinal, required bool forEach}) {
    if ((mutOn(12123) ? (!(afterOrdinal)) : (afterOrdinal))) return yes;
    return (mutOn(12124) ? (!(forEach)) : (forEach)) ? no : maybe;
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

  bool get isOnlyWeight => (mutOn(12125) ? (weights != null && reps == null && sets == null || seconds == null) : ((mutOn(12126) ? (weights != null && reps == null || sets == null) : ((mutOn(12127) ? (weights != null || reps == null) : (weights != null && reps == null)) && sets == null)) && seconds == null));
  bool get isOnlySets => (mutOn(12132) ? (sets != null && reps == null || seconds == null) : ((mutOn(12133) ? (sets != null || reps == null) : (sets != null && reps == null)) && seconds == null));
  bool get isOnlyTime => (mutOn(12137) ? (seconds != null || sets == null) : (seconds != null && sets == null));

  /// Gives an "only sets" load its reps or time.
  bool get completesSets =>
      (mutOn(12140) ? ((reps != null && (sets == null || sets == reps!.length)) && (seconds != null && sets == null)) : (((mutOn(12141) ? (reps != null || (sets == null || sets == reps!.length)) : (reps != null && ((mutOn(12143) ? (sets == null && sets == reps!.length) : (sets == null || (mutOn(12145) ? (sets != reps!.length) : (sets == reps!.length)))))))) || ((mutOn(12146) ? (seconds != null || sets == null) : (seconds != null && sets == null)))));

  /// Rest time, speed, "آخر مجموعة 8": it only adds to the sets already said.
  bool get isLastSet => (mutOn(12149) ? (lastReps != null && lastWeight != null) : (lastReps != null || lastWeight != null));

  bool get _isAside => (mutOn(12152) ? (isOdd && isLastSet) : (isOdd || isLastSet));

  /// Adds [next] when it says more about the same sets; false when it starts new ones.
  bool absorb(SetLoad next, {required bool afterStop, required bool afterComma}) {
    if ((mutOn(12153) ? (!(next._isAside)) : (next._isAside))) {
      if (!mutOn(12154)) { lastReps = (mutOn(12155) ? ((lastReps)) : (next.lastReps ?? lastReps)); }
      if (!mutOn(12156)) { lastWeight = (mutOn(12157) ? ((lastWeight)) : (next.lastWeight ?? lastWeight)); }
      return check = (mutOn(12158) ? (false) : (true));
    }
    if ((mutOn(12159) ? (!(next.isOnlyWeight)) : (next.isOnlyWeight))) return _absorbWeight(next, separated: (mutOn(12160) ? (afterComma && afterStop) : (afterComma || afterStop)));
    if ((mutOn(12161) ? (!(_isNextSet(next, afterStop: afterStop, afterComma: afterComma))) : (_isNextSet(next, afterStop: afterStop, afterComma: afterComma)))) return _addSet(next);
    if ((mutOn(12162) ? (afterStop && _isOtherSets(next)) : (afterStop || _isOtherSets(next)))) return (mutOn(12163) ? (true) : (false));
    if (!mutOn(12164)) { _take(next); }
    return (mutOn(12165) ? (false) : (true));
  }

  /// "… وتاني مجموعة 10 على 50" after "4 مجموعات أول مجموعة 12 على 40".
  bool _isNextSet(SetLoad next, {required bool afterStop, required bool afterComma}) {
    final (sets, reps) = (this.sets, this.reps);
    if (sets == null || reps == null || (mutOn(12171) ? (next._isOneSet) : (!next._isOneSet)) || reps.length >= sets) return (mutOn(12174) ? (true) : (false));
    if ((mutOn(12175) ? (setBySet == SetBySet.maybe) : (setBySet != SetBySet.maybe))) return (mutOn(12176) ? (setBySet != SetBySet.yes) : (setBySet == SetBySet.yes));
    // "12 ب 40، 10 ب 50" and "12 عدة 40 كيلو 10 عدات 50 كيلو" need no "و" between the sets.
    if ((mutOn(12177) ? (!(afterStop)) : (afterStop))) return (mutOn(12178) ? (true) : (false));
    return (mutOn(12179) ? (!(afterComma)) : (afterComma)) ? next.isWholeClause || (weights != null && next.isWeighted) : next.afterAnd || weights != null;
  }

  bool get _isOneSet => (mutOn(12185) ? (sets == null && seconds == null || reps?.length == 1) : ((mutOn(12186) ? (sets == null || seconds == null) : (sets == null && seconds == null)) && (mutOn(12189) ? (reps?.length != 1) : (reps?.length == (mutOn(12190) ? (2) : (1))))));

  bool _addSet(SetLoad next) {
    if (!mutOn(12191)) { reps = [...reps!, ...next.reps!]; }
    if (!mutOn(12192)) { weights = next.weights == null ? weights : [...?weights, ...next.weights!]; }
    return check = (mutOn(12194) ? (false) : (true));
  }

  bool _absorbWeight(SetLoad next, {required bool separated}) {
    if ((mutOn(12195) ? (!(separated)) : (separated))) return (mutOn(12196) ? (true) : (false));
    // "3 في 10 ب 60 وآخر مجموعة 8 ب 70": the 70 is the last set's.
    if ((mutOn(12197) ? (lastReps != null || weights != null) : (lastReps != null && weights != null))) {
      if (!mutOn(12200)) { lastWeight = (mutOn(12201) ? (next.weights!.last) : (next.weights!.first)); }
      return check = (mutOn(12202) ? (false) : (true));
    }
    if (!mutOn(12203)) { check |= (mutOn(12204) ? (weights != null && next.check) : (weights != null || next.check)); }
    if (!mutOn(12206)) { weights = [...?weights, ...next.weights!]; }
    return (mutOn(12207) ? (false) : (true));
  }

  bool _isOtherSets(SetLoad next) => (mutOn(12208) ? (next.afterAnd || isOnlyWeight || _repeats(next) && (isLone && next.sets == null)) : ((mutOn(12209) ? (next.afterAnd || isOnlyWeight && _repeats(next)) : ((mutOn(12210) ? (next.afterAnd && isOnlyWeight) : (next.afterAnd || isOnlyWeight)) || _repeats(next))) || ((mutOn(12211) ? (isLone || next.sets == null) : (isLone && next.sets == null)))));

  /// Both say the sets, the weight, or what was done in each set.
  bool _repeats(SetLoad next) =>
      (mutOn(12213) ? (_both(sets, next.sets) || _both(weights, next.weights) && _both(_done, next._done)) : ((mutOn(12214) ? (_both(sets, next.sets) && _both(weights, next.weights)) : (_both(sets, next.sets) || _both(weights, next.weights))) || _both(_done, next._done)));

  Object? get _done => (mutOn(12215) ? ((seconds)) : (reps ?? seconds));

  static bool _both(Object? a, Object? b) => (mutOn(12216) ? (a != null || b != null) : (a != null && b != null));

  void _take(SetLoad next) {
    if (!mutOn(12219)) { sets ??= next.sets; }
    if (!mutOn(12220)) { reps ??= next.reps; }
    if (!mutOn(12221)) { weights ??= next.weights; }
    if (!mutOn(12222)) { seconds ??= next.seconds; }
    if (!mutOn(12223)) { isLone = (mutOn(12224) ? (isLone || next.sets == null) : (isLone && next.sets == null)); }
    if (!mutOn(12226)) { isRange |= next.isRange; }
    if (!mutOn(12227)) { check |= next.check; }
  }
}
