import 'dart:math';

import 'same_as_before.dart';
import 'set_load.dart';

/// One set as the report says it; null where the report doesn't say.
class ReportedSet {
  final int? reps;
  final double? weight;
  final int? seconds;

  const ReportedSet({this.reps, this.weight, this.seconds});
}

/// The sets of one exercise, built from everything the coach said about it.
class ReportedSets {
  /// The app's own limits for one exercise (ExerciseSetEntry on the backend).
  static const int maxSets = 10;
  static const int maxReps = 999;
  static const int maxSeconds = 999;
  static const double maxWeight = 500;

  final List<ReportedSet> sets;

  /// The numbers were unusual or incomplete, so the coach should compare them with the text.
  final bool needsCheck;

  const ReportedSets(this.sets, {this.needsCheck = false});

  bool get isTimed => sets.any((s) => s.seconds != null);

  /// Longer than the app can keep as one exercise (20 minutes of treadmill).
  bool get isTooLong => sets.any((s) => (s.seconds ?? 0) > maxSeconds);

  /// These sets for an exercise the coach said went like the one before it ("ليج كيرل زيها"):
  /// what was not said comes from [previous], as far as [what] reaches. Whatever is copied is
  /// marked for the coach to check, since it was never said for this exercise.
  ReportedSets sameAs(ReportedSets previous, SameAs what) {
    final source = previous._saidSame(what);
    if (source.isEmpty) return this;
    return what == SameAs.weight ? _filledFrom(source, count: max(sets.length, 1)) : _likeSets(source);
  }

  /// The part of these sets that [what] speaks of; empty when there is nothing of it to take.
  List<ReportedSet> _saidSame(SameAs what) => switch (what) {
        SameAs.everything => sets,
        SameAs.count => [for (final s in sets) ReportedSet(reps: s.reps, seconds: s.seconds)],
        SameAs.weight => _weights,
      };

  /// "زيها" or "نفس العدات": the sets of [source], except what the coach said for this exercise.
  ReportedSets _likeSets(List<ReportedSet> source) {
    final reps = _onlyReps;
    if (reps != null) return _checked([for (final s in source) ReportedSet(reps: reps, weight: s.weight)]);
    if (_saysWhatWasDone) return this;
    return _filledFrom(source, count: sets.length > 1 ? sets.length : source.length);
  }

  /// "زيها بس 15 عدة": one count of reps and nothing else, so the sets and the weight are still
  /// the previous ones.
  int? get _onlyReps => sets.length == 1 && _isOnlyReps(sets.single) ? sets.single.reps : null;

  static bool _isOnlyReps(ReportedSet s) => s.reps != null && !_saysLoadOrTime(s);

  static bool _saysLoadOrTime(ReportedSet s) => s.weight != null || s.seconds != null;

  /// Reps or time said for this exercise itself: these are never replaced.
  bool get _saysWhatWasDone => sets.any((s) => s.reps != null || s.seconds != null);

  ReportedSets _filledFrom(List<ReportedSet> source, {required int count}) =>
      _checked([for (var i = 0; i < count; i++) _filled(_at(sets, i), _at(source, i)!)]);

  static ReportedSets _checked(List<ReportedSet> sets) => ReportedSets(sets, needsCheck: true);

  /// The weight of each set alone; empty when no weight was said.
  List<ReportedSet> get _weights =>
      sets.any((s) => s.weight != null) ? [for (final s in sets) ReportedSet(weight: s.weight)] : const [];

  /// The set at [i], or the last one when there are fewer.
  static ReportedSet? _at(List<ReportedSet> sets, int i) => sets.isEmpty ? null : sets[i < sets.length ? i : sets.length - 1];

  static ReportedSet _filled(ReportedSet? own, ReportedSet from) => ReportedSet(
        reps: own?.reps ?? from.reps,
        weight: own?.weight ?? from.weight,
        seconds: own?.seconds ?? from.seconds,
      );

  factory ReportedSets.from(List<SetLoad> loads) {
    final groups = _joined(loads);
    final sets = [for (final g in groups) ..._expand(g)];
    final mixed = sets.any((s) => s.seconds != null) && sets.any((s) => s.reps != null);
    return ReportedSets(
      sets.take(maxSets).toList(),
      needsCheck: groups.length > 1 || sets.length > maxSets || mixed || groups.any(_isUnusual),
    );
  }

  /// Puts a weight said apart ("ليج بريس 100 كيلو") and "3 مجموعات … كل مجموعة 10" onto their sets.
  static List<SetLoad> _joined(List<SetLoad> loads) {
    final out = <SetLoad>[];
    List<double>? waiting;
    for (final load in loads) {
      final last = out.lastOrNull;
      if (load.isOnlyWeight) {
        waiting = last == null ? load.weights : null;
        if (last != null) _addWeight(last, load);
      } else if (_canComplete(last, load)) {
        _complete(last!, load);
      } else {
        final both = load.weights != null && waiting != null;
        // "ب 40 وب 50 وب 60 في 10": a set of 10 with each weight.
        final each = both && load.sets == null && load.reps?.length == 1;
        final weights = each ? [...waiting, ...load.weights!] : load.weights ?? waiting;
        out.add(_copy(load, weights: weights, check: both));
        if (each) out.last.sets = weights!.length.toDouble();
        waiting = null;
      }
    }
    return waiting == null ? out : [...out, SetLoad(weights: waiting, isLone: true)];
  }

  static void _addWeight(SetLoad sets, SetLoad weight) => sets
    ..check = sets.check || weight.check || sets.weights != null
    ..weights ??= weight.weights;

  static bool _canComplete(SetLoad? sets, SetLoad rest) =>
      sets != null && sets.isOnlySets && rest.completesSets;

  static void _complete(SetLoad sets, SetLoad rest) {
    final weightsChanged = sets.weights != null && rest.weights != null;
    sets
      ..reps = rest.reps
      ..seconds = rest.seconds
      ..weights = weightsChanged ? [...sets.weights!, ...rest.weights!] : sets.weights ?? rest.weights
      ..lastReps = rest.lastReps
      ..lastWeight = rest.lastWeight ?? sets.lastWeight
      ..isRange = rest.isRange
      ..check = sets.check || rest.check || weightsChanged;
  }

  static SetLoad _copy(SetLoad l, {required List<double>? weights, required bool check}) => SetLoad(
        sets: l.sets,
        reps: l.reps,
        weights: weights,
        seconds: l.seconds,
        lastReps: l.lastReps,
        lastWeight: l.lastWeight,
        isRange: l.isRange,
        isLone: l.isLone,
        check: l.check || check,
      );

  /// "10 عدات ب 40 و45 و50" is a set for each weight.
  static int _countOf(SetLoad l) =>
      (l.sets?.floor() ?? max(l.reps?.length ?? 1, l.weights?.length ?? 1)).clamp(1, maxSets);

  static bool _isUnusual(SetLoad l) {
    final said = l.sets ?? _countOf(l).toDouble();
    final count = _countOf(l);
    return l.check ||
        l.isLone ||
        (l.sets == null && l.seconds == null) ||
        said != count ||
        _mismatched(l.reps, count) ||
        _mismatched(l.weights, count) ||
        (l.reps ?? const []).any((r) => _reps(r) == null) ||
        (l.weights ?? const []).any((w) => _weight(w) == null);
  }

  /// "12 10 8" for 4 sets.
  static bool _mismatched(List<double>? values, int count) =>
      values != null && values.length > 1 && values.length != count;

  static List<ReportedSet> _expand(SetLoad l) {
    final last = _countOf(l) - 1;
    return [
      for (var i = 0; i <= last; i++)
        ReportedSet(
          reps: _reps((i == last && l.reps != null ? l.lastReps : null) ?? _valueAt(l.reps, i)),
          weight: _weight((i == last ? l.lastWeight : null) ?? _valueAt(l.weights, i)),
          seconds: l.seconds?.round(),
        ),
    ];
  }

  static double? _valueAt(List<double>? values, int i) {
    if (values == null || values.isEmpty) return null;
    return i < values.length ? values[i] : values.last;
  }

  static int? _reps(double? value) =>
      value == null || value < 1 || value > maxReps || value != value.floorToDouble() ? null : value.toInt();

  static double? _weight(double? value) => value == null || value < 0 || value > maxWeight ? null : value;
}
