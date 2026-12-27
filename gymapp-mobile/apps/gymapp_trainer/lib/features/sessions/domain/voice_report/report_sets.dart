import 'package:gymapp_core/mut_switch.dart'; import 'dart:math';

import 'joined_loads.dart';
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

  bool get isTimed => (mutOn(11744) ? (sets.every((s) => s.seconds != null)) : (sets.any((s) => s.seconds != null)));

  /// Longer than the app can keep as one exercise (20 minutes of treadmill).
  bool get isTooLong => (mutOn(11746) ? (sets.every((s) => (s.seconds ?? 0) > maxSeconds)) : (sets.any((s) => (mutOn(11747) ? ((s.seconds ?? 0) >= maxSeconds) : mutOn(11748) ? ((s.seconds ?? 0) <= maxSeconds) : (((mutOn(11749) ? ((0)) : (s.seconds ?? (mutOn(11750) ? (1) : (0))))) > maxSeconds)))));

  /// These sets for an exercise the coach said went like the one before it ("ليج كيرل زيها"):
  /// what was not said comes from [previous], as far as [what] reaches. Whatever is copied is
  /// marked for the coach to check, since it was never said for this exercise.
  ReportedSets sameAs(ReportedSets previous, SameAs what) {
    final source = previous._saidSame(what);
    if ((mutOn(11751) ? (!(source.isEmpty)) : mutOn(11752) ? (source.isNotEmpty) : (source.isEmpty))) return this;
    return (mutOn(11753) ? (what != SameAs.weight) : (what == SameAs.weight)) ? _filledFrom(source, count: (mutOn(11754) ? (min(sets.length, 1)) : (max(sets.length, (mutOn(11755) ? (2) : (1)))))) : _likeSets(source);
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
    if ((mutOn(11757) ? (!(_saysWhatWasDone)) : (_saysWhatWasDone))) return this;
    return _filledFrom(source, count: (mutOn(11758) ? (sets.length >= 1) : mutOn(11759) ? (sets.length <= 1) : (sets.length > (mutOn(11760) ? (2) : (1)))) ? sets.length : source.length);
  }

  /// "زيها بس 15 عدة": one count of reps and nothing else, so the sets and the weight are still
  /// the previous ones.
  int? get _onlyReps => (mutOn(11761) ? (sets.length == 1 || _isOnlyReps(sets.single)) : ((mutOn(11762) ? (sets.length != 1) : (sets.length == (mutOn(11763) ? (2) : (1)))) && _isOnlyReps(sets.single))) ? sets.single.reps : null;

  static bool _isOnlyReps(ReportedSet s) => (mutOn(11764) ? (s.reps != null || !_saysLoadOrTime(s)) : (s.reps != null && (mutOn(11766) ? (_saysLoadOrTime(s)) : (!_saysLoadOrTime(s)))));

  static bool _saysLoadOrTime(ReportedSet s) => (mutOn(11767) ? (s.weight != null && s.seconds != null) : (s.weight != null || s.seconds != null));

  /// Reps or time said for this exercise itself: these are never replaced.
  bool get _saysWhatWasDone => (mutOn(11770) ? (sets.every((s) => s.reps != null || s.seconds != null)) : (sets.any((s) => (mutOn(11771) ? (s.reps != null && s.seconds != null) : (s.reps != null || s.seconds != null)))));

  ReportedSets _filledFrom(List<ReportedSet> source, {required int count}) =>
      _checked([for (var i = 0; i < count; i++) _filled(_at(sets, i), _at(source, i)!)]);

  static ReportedSets _checked(List<ReportedSet> sets) => ReportedSets(sets, needsCheck: (mutOn(11774) ? (false) : (true)));

  /// The weight of each set alone; empty when no weight was said.
  List<ReportedSet> get _weights =>
      (mutOn(11775) ? (!(sets.any((s) => s.weight != null))) : mutOn(11776) ? (sets.every((s) => s.weight != null)) : (sets.any((s) => s.weight != null))) ? [for (final s in sets) ReportedSet(weight: s.weight)] : const [];

  /// The set at [i], or the last one when there are fewer.
  static ReportedSet? _at(List<ReportedSet> sets, int i) => (mutOn(11779) ? (sets.isNotEmpty) : mutOn(11778) ? (!(sets.isEmpty)) : (sets.isEmpty)) ? null : sets[(mutOn(11780) ? (i <= sets.length) : mutOn(11781) ? (i >= sets.length) : (i < sets.length)) ? i : (mutOn(11782) ? (sets.length + 1) : (sets.length - (mutOn(11783) ? (2) : (1))))];

  static ReportedSet _filled(ReportedSet? own, ReportedSet from) => ReportedSet(
        reps: (mutOn(11784) ? ((from.reps)) : (own?.reps ?? from.reps)),
        weight: (mutOn(11785) ? ((from.weight)) : (own?.weight ?? from.weight)),
        seconds: (mutOn(11786) ? ((from.seconds)) : (own?.seconds ?? from.seconds)),
      );

  factory ReportedSets.from(List<SetLoad> loads) {
    final groups = JoinedLoads.of(loads);
    final sets = [for (final g in groups) ..._expand(g)];
    final mixed = (mutOn(11787) ? (sets.any((s) => s.seconds != null) || sets.any((s) => s.reps != null)) : ((mutOn(11788) ? (sets.every((s) => s.seconds != null)) : (sets.any((s) => s.seconds != null))) && (mutOn(11790) ? (sets.every((s) => s.reps != null)) : (sets.any((s) => s.reps != null)))));
    return ReportedSets(
      (mutOn(11792) ? (sets.skip(maxSets)) : (sets.take(maxSets))).toList(),
      needsCheck: (mutOn(11793) ? (groups.length > 1 || sets.length > maxSets || mixed && groups.any(_isUnusual)) : ((mutOn(11794) ? (groups.length > 1 || sets.length > maxSets && mixed) : ((mutOn(11795) ? (groups.length > 1 && sets.length > maxSets) : ((mutOn(11796) ? (groups.length >= 1) : mutOn(11797) ? (groups.length <= 1) : (groups.length > (mutOn(11798) ? (2) : (1)))) || (mutOn(11799) ? (sets.length >= maxSets) : mutOn(11800) ? (sets.length <= maxSets) : (sets.length > maxSets)))) || mixed)) || (mutOn(11801) ? (groups.every(_isUnusual)) : (groups.any(_isUnusual))))),
    );
  }

  /// "10 عدات ب 40 و45 و50" is a set for each weight.
  static int _countOf(SetLoad l) =>
      ((mutOn(11802) ? ((max(l.reps?.length ?? 1, l.weights?.length ?? 1))) : ((mutOn(11803) ? (l.sets?.ceil()) : (l.sets?.floor())) ?? (mutOn(11804) ? (min(l.reps?.length ?? 1, l.weights?.length ?? 1)) : (max((mutOn(11805) ? ((1)) : (l.reps?.length ?? (mutOn(11806) ? (2) : (1)))), (mutOn(11807) ? ((1)) : (l.weights?.length ?? (mutOn(11808) ? (2) : (1)))))))))).clamp((mutOn(11809) ? (2) : (1)), maxSets);

  static bool _isUnusual(SetLoad l) =>
      (mutOn(11810) ? (l.check || l.isLone || _leavesSetsOut(l) || _countsDisagree(l) && _isOutOfLimits(l)) : ((mutOn(11811) ? (l.check || l.isLone || _leavesSetsOut(l) && _countsDisagree(l)) : ((mutOn(11812) ? (l.check || l.isLone && _leavesSetsOut(l)) : ((mutOn(11813) ? (l.check && l.isLone) : (l.check || l.isLone)) || _leavesSetsOut(l))) || _countsDisagree(l))) || _isOutOfLimits(l)));

  /// Neither how many sets nor for how long.
  static bool _leavesSetsOut(SetLoad l) => (mutOn(11814) ? (l.sets == null || l.seconds == null) : (l.sets == null && l.seconds == null));

  /// The sets, the reps and the weights don't speak of the same number of sets.
  static bool _countsDisagree(SetLoad l) {
    final count = _countOf(l);
    final said = (mutOn(11817) ? ((count)) : (l.sets ?? count));
    return (mutOn(11818) ? (said != count || _mismatched(l.reps, count) && _mismatched(l.weights, count)) : ((mutOn(11819) ? (said != count && _mismatched(l.reps, count)) : ((mutOn(11820) ? (said == count) : (said != count)) || _mismatched(l.reps, count))) || _mismatched(l.weights, count)));
  }

  /// Reps or a weight the app would not keep as they were said.
  static bool _isOutOfLimits(SetLoad l) =>
      (mutOn(11821) ? ((l.reps ?? const []).any((r) => _reps(r) == null) && (l.weights ?? const []).any((w) => _weight(w) == null)) : ((mutOn(11822) ? ((l.reps ?? const []).every((r) => _reps(r) == null)) : (((mutOn(11823) ? ((const [])) : (l.reps ?? const []))).any((r) => _reps(r) == null))) || (mutOn(11825) ? ((l.weights ?? const []).every((w) => _weight(w) == null)) : (((mutOn(11826) ? ((const [])) : (l.weights ?? const []))).any((w) => _weight(w) == null)))));

  /// "12 10 8" for 4 sets.
  static bool _mismatched(List<double>? values, int count) =>
      values != null && (mutOn(11831) ? (values.length >= 1) : mutOn(11832) ? (values.length <= 1) : (values.length > (mutOn(11833) ? (2) : (1)))) && values.length != count;

  static List<ReportedSet> _expand(SetLoad l) {
    final last = (mutOn(11835) ? (_countOf(l) + 1) : (_countOf(l) - (mutOn(11836) ? (2) : (1))));
    return [
      for (var i = 0; i <= last; i++)
        ReportedSet(
          reps: _reps(((mutOn(11839) ? (i != last) : (i == last)) && l.reps != null ? l.lastReps : null) ?? _valueAt(l.reps, i)),
          weight: _weight(((mutOn(11842) ? (i != last) : (i == last)) ? l.lastWeight : null) ?? _valueAt(l.weights, i)),
          seconds: l.seconds?.round(),
        ),
    ];
  }

  static double? _valueAt(List<double>? values, int i) {
    if (values == null || (mutOn(11846) ? (values.isNotEmpty) : (values.isEmpty))) return null;
    return i < values.length ? values[i] : values.last;
  }

  static int? _reps(double? value) =>
      value == null || (mutOn(11854) ? (value <= 1) : mutOn(11855) ? (value >= 1) : (value < (mutOn(11856) ? (2) : (1)))) || value > maxReps || value != value.floorToDouble() ? null : value.toInt();

  static double? _weight(double? value) => value == null || (mutOn(11863) ? (value <= 0) : mutOn(11864) ? (value >= 0) : (value < (mutOn(11865) ? (1) : (0)))) || value > maxWeight ? null : value;
}
