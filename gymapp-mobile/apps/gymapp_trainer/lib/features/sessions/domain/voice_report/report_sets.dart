import 'package:gymapp_core/mut_switch.dart'; import 'dart:math';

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

  bool get isTimed => (mutOn(11602) ? (sets.every((s) => s.seconds != null)) : (sets.any((s) => s.seconds != null)));

  /// Longer than the app can keep as one exercise (20 minutes of treadmill).
  bool get isTooLong => (mutOn(11604) ? (sets.every((s) => (s.seconds ?? 0) > maxSeconds)) : (sets.any((s) => (mutOn(11605) ? ((s.seconds ?? 0) >= maxSeconds) : mutOn(11606) ? ((s.seconds ?? 0) <= maxSeconds) : (((mutOn(11607) ? ((0)) : (s.seconds ?? (mutOn(11608) ? (1) : (0))))) > maxSeconds)))));

  /// These sets for an exercise the coach said went like the one before it ("ليج كيرل زيها"):
  /// what was not said comes from [previous], as far as [what] reaches. Whatever is copied is
  /// marked for the coach to check, since it was never said for this exercise.
  ReportedSets sameAs(ReportedSets previous, SameAs what) {
    final source = previous._saidSame(what);
    if ((mutOn(11609) ? (!(source.isEmpty)) : mutOn(11610) ? (source.isNotEmpty) : (source.isEmpty))) return this;
    return (mutOn(11611) ? (what != SameAs.weight) : (what == SameAs.weight)) ? _filledFrom(source, count: (mutOn(11612) ? (min(sets.length, 1)) : (max(sets.length, (mutOn(11613) ? (2) : (1)))))) : _likeSets(source);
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
    if ((mutOn(11615) ? (!(_saysWhatWasDone)) : (_saysWhatWasDone))) return this;
    return _filledFrom(source, count: (mutOn(11616) ? (sets.length >= 1) : mutOn(11617) ? (sets.length <= 1) : (sets.length > (mutOn(11618) ? (2) : (1)))) ? sets.length : source.length);
  }

  /// "زيها بس 15 عدة": one count of reps and nothing else, so the sets and the weight are still
  /// the previous ones.
  int? get _onlyReps => (mutOn(11619) ? (sets.length == 1 || _isOnlyReps(sets.single)) : ((mutOn(11620) ? (sets.length != 1) : (sets.length == (mutOn(11621) ? (2) : (1)))) && _isOnlyReps(sets.single))) ? sets.single.reps : null;

  static bool _isOnlyReps(ReportedSet s) => (mutOn(11622) ? (s.reps != null || !_saysLoadOrTime(s)) : (s.reps != null && (mutOn(11624) ? (_saysLoadOrTime(s)) : (!_saysLoadOrTime(s)))));

  static bool _saysLoadOrTime(ReportedSet s) => (mutOn(11625) ? (s.weight != null && s.seconds != null) : (s.weight != null || s.seconds != null));

  /// Reps or time said for this exercise itself: these are never replaced.
  bool get _saysWhatWasDone => (mutOn(11628) ? (sets.every((s) => s.reps != null || s.seconds != null)) : (sets.any((s) => (mutOn(11629) ? (s.reps != null && s.seconds != null) : (s.reps != null || s.seconds != null)))));

  ReportedSets _filledFrom(List<ReportedSet> source, {required int count}) =>
      _checked([for (var i = 0; i < count; i++) _filled(_at(sets, i), _at(source, i)!)]);

  static ReportedSets _checked(List<ReportedSet> sets) => ReportedSets(sets, needsCheck: (mutOn(11632) ? (false) : (true)));

  /// The weight of each set alone; empty when no weight was said.
  List<ReportedSet> get _weights =>
      (mutOn(11633) ? (!(sets.any((s) => s.weight != null))) : mutOn(11634) ? (sets.every((s) => s.weight != null)) : (sets.any((s) => s.weight != null))) ? [for (final s in sets) ReportedSet(weight: s.weight)] : const [];

  /// The set at [i], or the last one when there are fewer.
  static ReportedSet? _at(List<ReportedSet> sets, int i) => (mutOn(11636) ? (!(sets.isEmpty)) : mutOn(11637) ? (sets.isNotEmpty) : (sets.isEmpty)) ? null : sets[(mutOn(11638) ? (i <= sets.length) : mutOn(11639) ? (i >= sets.length) : (i < sets.length)) ? i : (mutOn(11640) ? (sets.length + 1) : (sets.length - (mutOn(11641) ? (2) : (1))))];

  static ReportedSet _filled(ReportedSet? own, ReportedSet from) => ReportedSet(
        reps: (mutOn(11642) ? ((from.reps)) : (own?.reps ?? from.reps)),
        weight: (mutOn(11643) ? ((from.weight)) : (own?.weight ?? from.weight)),
        seconds: (mutOn(11644) ? ((from.seconds)) : (own?.seconds ?? from.seconds)),
      );

  factory ReportedSets.from(List<SetLoad> loads) {
    final groups = _joined(loads);
    final sets = [for (final g in groups) ..._expand(g)];
    final mixed = (mutOn(11645) ? (sets.any((s) => s.seconds != null) || sets.any((s) => s.reps != null)) : ((mutOn(11646) ? (sets.every((s) => s.seconds != null)) : (sets.any((s) => s.seconds != null))) && (mutOn(11648) ? (sets.every((s) => s.reps != null)) : (sets.any((s) => s.reps != null)))));
    return ReportedSets(
      (mutOn(11650) ? (sets.skip(maxSets)) : (sets.take(maxSets))).toList(),
      needsCheck: (mutOn(11651) ? (groups.length > 1 || sets.length > maxSets || mixed && groups.any(_isUnusual)) : ((mutOn(11652) ? (groups.length > 1 || sets.length > maxSets && mixed) : ((mutOn(11653) ? (groups.length > 1 && sets.length > maxSets) : ((mutOn(11654) ? (groups.length >= 1) : mutOn(11655) ? (groups.length <= 1) : (groups.length > (mutOn(11656) ? (2) : (1)))) || (mutOn(11657) ? (sets.length >= maxSets) : mutOn(11658) ? (sets.length <= maxSets) : (sets.length > maxSets)))) || mixed)) || (mutOn(11659) ? (groups.every(_isUnusual)) : (groups.any(_isUnusual))))),
    );
  }

  /// Puts a weight said apart ("ليج بريس 100 كيلو") and "3 مجموعات … كل مجموعة 10" onto their sets.
  static List<SetLoad> _joined(List<SetLoad> loads) {
    final out = <SetLoad>[];
    List<double>? waiting;
    for (final load in loads) {
      final last = (mutOn(11660) ? (out.firstOrNull) : (out.lastOrNull));
      if ((mutOn(11661) ? (!(load.isOnlyWeight)) : (load.isOnlyWeight))) {
        if (!mutOn(11662)) { waiting = last == null ? load.weights : null; }
        if (last != null) if (!mutOn(11665)) { _addWeight(last, load); }
      } else if ((mutOn(11666) ? (!(_canComplete(last, load))) : (_canComplete(last, load)))) {
        if (!mutOn(11667)) { _complete(last!, load); }
      } else {
        if (!mutOn(11668)) { out.add(_copy(load, weights: (mutOn(11669) ? ((waiting)) : (load.weights ?? waiting)), check: (mutOn(11670) ? (load.weights != null || waiting != null) : (load.weights != null && waiting != null)))); }
        if (!mutOn(11673)) { waiting = null; }
      }
    }
    return waiting == null ? out : [...out, SetLoad(weights: waiting, isLone: (mutOn(11675) ? (false) : (true)))];
  }

  static void _addWeight(SetLoad sets, SetLoad weight) => sets
    ..check = (mutOn(11676) ? (sets.check && sets.weights != null) : (sets.check || sets.weights != null))
    ..weights ??= weight.weights;

  static bool _canComplete(SetLoad? sets, SetLoad rest) =>
      (mutOn(11678) ? (sets != null && sets.isOnlySets || rest.completesSets) : (sets != null && sets.isOnlySets && rest.completesSets));

  static void _complete(SetLoad sets, SetLoad rest) {
    if (!mutOn(11681)) { sets
      ..reps = rest.reps
      ..seconds = rest.seconds
      ..weights ??= rest.weights
      ..lastReps = rest.lastReps
      ..isRange = rest.isRange
      ..check = (mutOn(11682) ? (sets.check && rest.check) : (sets.check || rest.check)); }
  }

  static SetLoad _copy(SetLoad l, {required List<double>? weights, required bool check}) => SetLoad(
        sets: l.sets,
        reps: l.reps,
        weights: weights,
        seconds: l.seconds,
        lastReps: l.lastReps,
        isRange: l.isRange,
        isLone: l.isLone,
        check: (mutOn(11683) ? (l.check && check) : (l.check || check)),
      );

  static int _countOf(SetLoad l) =>
      (mutOn(11684) ? ((l.sets ?? l.reps?.length ?? l.weights?.length ?? 1).ceil()) : (((mutOn(11685) ? ((1)) : ((mutOn(11686) ? ((l.weights?.length)) : ((mutOn(11687) ? ((l.reps?.length)) : (l.sets ?? l.reps?.length)) ?? l.weights?.length)) ?? (mutOn(11688) ? (2) : (1))))).floor())).clamp((mutOn(11689) ? (2) : (1)), maxSets);

  static bool _isUnusual(SetLoad l) {
    final said = (mutOn(11690) ? ((_countOf(l).toDouble())) : (l.sets ?? _countOf(l).toDouble()));
    final count = _countOf(l);
    return (mutOn(11691) ? (l.check ||
        l.isLone ||
        (l.sets == null && l.seconds == null) ||
        said != count ||
        _mismatched(l.reps, count) ||
        _mismatched(l.weights, count) ||
        (l.reps ?? const []).any((r) => _reps(r) == null) &&
        (l.weights ?? const []).any((w) => _weight(w) == null)) : ((mutOn(11692) ? (l.check ||
        l.isLone ||
        (l.sets == null && l.seconds == null) ||
        said != count ||
        _mismatched(l.reps, count) ||
        _mismatched(l.weights, count) &&
        (l.reps ?? const []).any((r) => _reps(r) == null)) : ((mutOn(11693) ? (l.check ||
        l.isLone ||
        (l.sets == null && l.seconds == null) ||
        said != count ||
        _mismatched(l.reps, count) &&
        _mismatched(l.weights, count)) : ((mutOn(11694) ? (l.check ||
        l.isLone ||
        (l.sets == null && l.seconds == null) ||
        said != count &&
        _mismatched(l.reps, count)) : ((mutOn(11695) ? (l.check ||
        l.isLone ||
        (l.sets == null && l.seconds == null) &&
        said != count) : ((mutOn(11696) ? (l.check ||
        l.isLone &&
        (l.sets == null && l.seconds == null)) : ((mutOn(11697) ? (l.check &&
        l.isLone) : (l.check ||
        l.isLone)) ||
        ((mutOn(11698) ? (l.sets == null || l.seconds == null) : (l.sets == null && l.seconds == null))))) ||
        (mutOn(11701) ? (said == count) : (said != count)))) ||
        _mismatched(l.reps, count))) ||
        _mismatched(l.weights, count))) ||
        (mutOn(11702) ? ((l.reps ?? const []).every((r) => _reps(r) == null)) : (((mutOn(11703) ? ((const [])) : (l.reps ?? const []))).any((r) => _reps(r) == null))))) ||
        (mutOn(11705) ? ((l.weights ?? const []).every((w) => _weight(w) == null)) : (((mutOn(11706) ? ((const [])) : (l.weights ?? const []))).any((w) => _weight(w) == null)))));
  }

  /// "12 10 8" for 4 sets.
  static bool _mismatched(List<double>? values, int count) =>
      values != null && (mutOn(11711) ? (values.length >= 1) : mutOn(11712) ? (values.length <= 1) : (values.length > (mutOn(11713) ? (2) : (1)))) && values.length != count;

  static List<ReportedSet> _expand(SetLoad l) {
    final count = _countOf(l);
    return [
      for (var i = 0; i < count; i++)
        ReportedSet(
          reps: _reps((mutOn(11716) ? (i != count - 1) : (i == (mutOn(11717) ? (count + 1) : (count - (mutOn(11718) ? (2) : (1)))))) && l.reps != null ? l.lastReps ?? _valueAt(l.reps, i) : _valueAt(l.reps, i)),
          weight: _weight(_valueAt(l.weights, i)),
          seconds: l.seconds?.round(),
        ),
    ];
  }

  static double? _valueAt(List<double>? values, int i) {
    if (values == null || (mutOn(11724) ? (values.isNotEmpty) : (values.isEmpty))) return null;
    return i < values.length ? values[i] : values.last;
  }

  static int? _reps(double? value) =>
      value == null || (mutOn(11732) ? (value <= 1) : mutOn(11733) ? (value >= 1) : (value < (mutOn(11734) ? (2) : (1)))) || value > maxReps || value != value.floorToDouble() ? null : value.toInt();

  static double? _weight(double? value) => value == null || (mutOn(11741) ? (value <= 0) : mutOn(11742) ? (value >= 0) : (value < (mutOn(11743) ? (1) : (0)))) || value > maxWeight ? null : value;
}
