import 'set_load.dart';

/// The loads of one exercise, joined where they were said in parts: a weight said apart
/// ("ليج بريس 100 كيلو") and "3 مجموعات … كل مجموعة 10" go onto their sets.
class JoinedLoads {
  final _out = <SetLoad>[];

  /// The weight said before any sets.
  SetLoad? _waiting;

  JoinedLoads._();

  static List<SetLoad> of(List<SetLoad> loads) {
    final joined = JoinedLoads._();
    loads.forEach(joined._add);
    return joined._finish();
  }

  void _add(SetLoad load) {
    final last = _out.lastOrNull;
    if (load.isOnlyWeight) {
      _addWeight(last, load);
    } else if (_canComplete(last, load)) {
      _complete(last!, load);
    } else {
      _addSets(load);
    }
  }

  List<SetLoad> _finish() => _waiting == null ? _out : [..._out, SetLoad(weights: _waiting!.weights, isLone: true)];

  void _addWeight(SetLoad? sets, SetLoad weight) {
    if (sets == null) {
      _waiting = _waiting == null ? weight : SetLoad(weights: [..._waiting!.weights!, ...weight.weights!], check: true);
      return;
    }
    sets
      ..check = sets.check || weight.check || sets.weights != null
      ..weights ??= weight.weights;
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
  static bool _isOneCountOfReps(SetLoad load) => load.sets == null && load.reps?.length == 1;

  /// "ب 40 وب 50 وب 60 في 10": a set of 10 with each weight.
  void _addSetForEach(List<double> weights, SetLoad load) =>
      _out.add(_copy(load, weights: weights, check: true)..sets = weights.length.toDouble());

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
}
