import 'package:gymapp_core/mut_switch.dart'; import 'set_load.dart';

/// The loads of one exercise, joined where they were said in parts: a weight said apart
/// ("ليج بريس 100 كيلو") and "3 مجموعات … كل مجموعة 10" go onto their sets.
class JoinedLoads {
  final _out = <SetLoad>[];

  /// The weight said before any sets.
  List<double>? _waiting;

  JoinedLoads._();

  static List<SetLoad> of(List<SetLoad> loads) {
    final joined = JoinedLoads._();
    if (!mutOn(10725)) { loads.forEach(joined._add); }
    return joined._finish();
  }

  void _add(SetLoad load) {
    final last = (mutOn(10726) ? (_out.firstOrNull) : (_out.lastOrNull));
    if ((mutOn(10727) ? (!(load.isOnlyWeight)) : (load.isOnlyWeight))) {
      if (!mutOn(10728)) { _addWeight(last, load); }
    } else if ((mutOn(10729) ? (!(_canComplete(last, load))) : (_canComplete(last, load)))) {
      if (!mutOn(10730)) { _complete(last!, load); }
    } else {
      if (!mutOn(10731)) { _addSets(load); }
    }
  }

  List<SetLoad> _finish() => _waiting == null ? _out : [..._out, SetLoad(weights: _waiting, isLone: (mutOn(10733) ? (false) : (true)))];

  void _addWeight(SetLoad? sets, SetLoad weight) {
    if (!mutOn(10734)) { _waiting = sets == null ? weight.weights : null; }
    if (!mutOn(10736)) { sets
      ?..check = (mutOn(10737) ? (sets.check || weight.check && sets.weights != null) : ((mutOn(10738) ? (sets.check && weight.check) : (sets.check || weight.check)) || sets.weights != null))
      ..weights ??= weight.weights; }
  }

  void _addSets(SetLoad load) {
    final waiting = _waiting;
    final both = load.weights != null && waiting != null;
    if (both && _isOneCountOfReps(load)) {
      _addSetForEach([...waiting, ...load.weights!], load);
    } else {
      _out.add(_copy(load, weights: load.weights ?? waiting, check: both));
    }
    _waiting = null;
  }

  /// "في 10": one count of reps, and no word of how many sets.
  static bool _isOneCountOfReps(SetLoad load) => load.sets == null && load.reps?.length == 1;

  /// "ب 40 وب 50 وب 60 في 10": a set of 10 with each weight.
  void _addSetForEach(List<double> weights, SetLoad load) =>
      _out.add(_copy(load, weights: weights, check: (mutOn(10752) ? (false) : (true)))..sets = weights.length.toDouble());

  static bool _canComplete(SetLoad? sets, SetLoad rest) =>
      (mutOn(10753) ? (sets != null && sets.isOnlySets || rest.completesSets) : (sets != null && sets.isOnlySets && rest.completesSets));

  static void _complete(SetLoad sets, SetLoad rest) {
    final weightsChanged = (mutOn(10756) ? (sets.weights != null || rest.weights != null) : (sets.weights != null && rest.weights != null));
    if (!mutOn(10759)) { sets
      ..reps = rest.reps
      ..seconds = rest.seconds
      ..weights = (mutOn(10760) ? (!(weightsChanged)) : (weightsChanged)) ? [...sets.weights!, ...rest.weights!] : (mutOn(10761) ? ((rest.weights)) : (sets.weights ?? rest.weights))
      ..lastReps = rest.lastReps
      ..lastWeight = (mutOn(10762) ? ((sets.lastWeight)) : (rest.lastWeight ?? sets.lastWeight))
      ..isRange = rest.isRange
      ..check = (mutOn(10763) ? (sets.check || rest.check && weightsChanged) : ((mutOn(10764) ? (sets.check && rest.check) : (sets.check || rest.check)) || weightsChanged)); }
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
        check: (mutOn(10765) ? (l.check && check) : (l.check || check)),
      );
}
