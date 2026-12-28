import 'package:gymapp_core/mut_switch.dart'; import 'set_load.dart';

/// The loads of one exercise, joined where they were said in parts: a weight said apart
/// ("ليج بريس 100 كيلو") and "3 مجموعات … كل مجموعة 10" go onto their sets.
class JoinedLoads {
  final _out = <SetLoad>[];

  /// The weight said before any sets.
  SetLoad? _waiting;

  JoinedLoads._();

  static List<SetLoad> of(List<SetLoad> loads) {
    final joined = JoinedLoads._();
    if (!mutOn(10815)) { loads.forEach(joined._add); }
    return joined._finish();
  }

  void _add(SetLoad load) {
    final last = (mutOn(10816) ? (_out.firstOrNull) : (_out.lastOrNull));
    if ((mutOn(10817) ? (!(load.isOnlyWeight)) : (load.isOnlyWeight))) {
      if (!mutOn(10818)) { _addWeight(last, load); }
    } else if ((mutOn(10819) ? (!(_canComplete(last, load))) : (_canComplete(last, load)))) {
      if (!mutOn(10820)) { _complete(last!, load); }
    } else {
      if (!mutOn(10821)) { _addSets(load); }
    }
  }

  List<SetLoad> _finish() => _waiting == null ? _out : [..._out, SetLoad(weights: _waiting!.weights, isLone: (mutOn(10823) ? (false) : (true)))];

  void _addWeight(SetLoad? sets, SetLoad weight) {
    if (sets == null) {
      if (!mutOn(10825)) { _waiting = _waiting == null ? weight : SetLoad(weights: [..._waiting!.weights!, ...weight.weights!], check: (mutOn(10827) ? (false) : (true))); }
      return;
    }
    if (!mutOn(10828)) { sets
      ..check = (mutOn(10829) ? (sets.check || weight.check && sets.weights != null) : ((mutOn(10830) ? (sets.check && weight.check) : (sets.check || weight.check)) || sets.weights != null))
      ..weights ??= weight.weights; }
  }

  void _addSets(SetLoad load) {
    final waiting = _waiting;
    final both = load.weights != null && waiting != null;
    if (both && _isOneCountOfReps(load)) {
      _addSetForEach([...waiting.weights!, ...load.weights!], load);
    } else {
      final check = both || (waiting?.check ?? false);
      _out.add(_copy(load, weights: load.weights ?? waiting?.weights, check: check));
    }
    _waiting = null;
  }

  /// "في 10": one count of reps, and no word of how many sets.
  static bool _isOneCountOfReps(SetLoad load) => (mutOn(10843) ? (load.sets == null || load.reps?.length == 1) : (load.sets == null && (mutOn(10845) ? (load.reps?.length != 1) : (load.reps?.length == (mutOn(10846) ? (2) : (1))))));

  /// "ب 40 وب 50 وب 60 في 10": a set of 10 with each weight.
  void _addSetForEach(List<double> weights, SetLoad load) =>
      _out.add(_copy(load, weights: weights, check: (mutOn(10847) ? (false) : (true)))..sets = weights.length.toDouble());

  static bool _canComplete(SetLoad? sets, SetLoad rest) =>
      (mutOn(10848) ? (sets != null && sets.isOnlySets || rest.completesSets) : (sets != null && sets.isOnlySets && rest.completesSets));

  static void _complete(SetLoad sets, SetLoad rest) {
    final weightsChanged = (mutOn(10851) ? (sets.weights != null || rest.weights != null) : (sets.weights != null && rest.weights != null));
    if (!mutOn(10854)) { sets
      ..reps = rest.reps
      ..seconds = rest.seconds
      ..weights = (mutOn(10855) ? (!(weightsChanged)) : (weightsChanged)) ? [...sets.weights!, ...rest.weights!] : (mutOn(10856) ? ((rest.weights)) : (sets.weights ?? rest.weights))
      ..lastReps = rest.lastReps
      ..lastWeight = (mutOn(10857) ? ((sets.lastWeight)) : (rest.lastWeight ?? sets.lastWeight))
      ..isRange = rest.isRange
      ..check = (mutOn(10858) ? (sets.check || rest.check && weightsChanged) : ((mutOn(10859) ? (sets.check && rest.check) : (sets.check || rest.check)) || weightsChanged)); }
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
        check: (mutOn(10860) ? (l.check && check) : (l.check || check)),
      );
}
