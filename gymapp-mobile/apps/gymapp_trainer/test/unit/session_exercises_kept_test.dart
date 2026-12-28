import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_draft.dart';

/// Saving replaces everything recorded for a session, so opening a session to change one number
/// must bring back all the rest: the order, every set, its note, times and the next target.
Map<String, dynamic> _entry(String sessionId, List<Map<String, dynamic>> sets, {String measure = 'reps', Map<String, dynamic>? target}) => {
      'sessionId': sessionId,
      'date': '2026-11-08',
      'dayLabel': 'Leg Day',
      'measure': measure,
      'setEntries': sets,
      'sets': sets.length,
      'reps': '8',
      'target': target,
    };

Map<String, dynamic> _exercise(String name, List<Map<String, dynamic>> entries, {Map<String, dynamic>? next}) =>
    {'key': name.toLowerCase(), 'name': name, 'entries': entries, 'nextTarget': next};

const _squatSets = [
  {'reps': 12, 'weight': 60, 'note': 'Good depth'},
  {'reps': 10, 'weight': 70, 'note': null},
  {'reps': 8, 'weight': 80, 'note': 'Assisted'},
];
const _lightSets = [
  {'reps': 15, 'weight': 20},
];
const _plankSets = [
  {'seconds': 60, 'note': null},
  {'seconds': 45, 'weight': 5, 'note': 'Hips up'},
];

ExerciseProgressModel _board({Map<String, dynamic>? squatNext, Map<String, dynamic>? plankNext, bool squatTwice = false}) => ExerciseProgressModel.fromJson({
      'summary': <String, dynamic>{},
      'days': [
        {'label': 'Leg Day', 'exerciseKeys': ['squat', 'plank']},
      ],
      'sessions': [
        {'sessionId': 's1', 'date': '2026-11-08', 'exerciseKeys': ['squat', 'plank']},
      ],
      'exercises': [
        _exercise('Curl', [_entry('s0', _squatSets)]),
        _exercise('Plank', [_entry('s1', _plankSets, measure: 'time')], next: plankNext),
        _exercise('Squat', [
          if (squatTwice) _entry('s1', _lightSets),
          _entry('s1', _squatSets, target: {'sets': 4, 'reps': '6-8', 'weight': 85}),
        ], next: squatNext),
      ],
    });

SessionExercisesDraft _opened() => SessionExercisesDraft()..loadSaved(_board(), 's1');

/// Last Leg Day filled in, with what the coach asked for next time.
ExerciseRowDraft _next(String name, {Map<String, dynamic>? squat, Map<String, dynamic>? plank}) =>
    SessionExercisesDraft.repeatOf(_board(squatNext: squat, plankNext: plank), 'Leg Day').firstWhere((r) => r.name == name);

List<double?> _kg(ExerciseRowDraft row) => [for (final s in row.sets) s.weight];

void main() {
  _savedSession();
  _nextTime();
  _limits();
}

void _savedSession() {
  test("only that session's exercises come back, in the order they were trained", () {
    expect(_opened().rows.map((r) => r.name), ['Squat', 'Plank']);
    expect(_opened().dayLabel, 'Leg Day');
  });

  // Warm-up sets, then the working sets later on: editing kept the last one only, and saving
  // deleted the other from the session.
  test('an exercise done twice in the session comes back twice', () {
    Map<String, dynamic> bench(String session, double kg) => _entry(session, [{'reps': 8, 'weight': kg}]);
    final board = ExerciseProgressModel.fromJson({
      'exercises': [
        {'key': 'bench press', 'name': 'Bench Press', 'entries': [bench('s1', 40), bench('s1', 80), bench('s0', 70)]},
      ],
      'sessions': [
        {'sessionId': 's1', 'sessionNumber': 2, 'date': '2026-11-02', 'exerciseKeys': ['bench press']},
      ],
    });

    final rows = (SessionExercisesDraft()..loadSaved(board, 's1')).rows;

    expect([for (final r in rows) '${r.name} ${_kg(r).first}'], ['Bench Press 40.0', 'Bench Press 80.0']);
  });

  test('taking the day off a saved session is sent, not left out', () {
    final draft = _opened()..clearDay();

    expect(draft.dayLabel, isNull);
    expect(draft.toJson()['dayLabel'], '', reason: 'nothing sent means "leave the day as it is"');
  });

  test('an exercise done twice in the session comes back twice, so saving again drops neither', () {
    final opened = SessionExercisesDraft()..loadSaved(_board(squatTwice: true), 's1');

    expect([for (final r in opened.rows) '${r.name} ${_kg(r)}'], [
      'Squat [20.0]',
      'Squat [60.0, 70.0, 80.0]',
      'Plank [null, 5.0]',
    ]);
  });

  test('every set comes back with its own reps, kilos and note, and is sent again unchanged', () {
    final squat = (_opened().toJson()['items'] as List).first as Map;

    expect(squat['setEntries'], [for (final s in _squatSets) {...s, 'seconds': null}]);
    expect(squat['target'], {'sets': 4, 'reps': '6-8', 'weight': 85.0, 'seconds': null});
  });

  test('a timed exercise comes back as time', () {
    final plank = _opened().rows.last;

    expect(plank.measure, ExerciseMeasure.time);
    expect([for (final s in plank.sets) (s.time, s.weight, s.note)], [('1:00', null, ''), ('45', 5.0, 'Hips up')]);
  });
}

void _nextTime() {
  test("last time's notes stay with last time", () {
    expect([for (final s in _next('Squat').sets) s.note], everyElement(isEmpty));
  });

  test('a target weight raises the heaviest set only; the lighter ones are the warm-up', () {
    expect(_kg(_next('Squat', squat: {'weight': 85})), [60, 70, 85]);
  });

  test('a target of sets and reps changes those, and keeps the kilos', () {
    final squat = _next('Squat', squat: {'sets': 4, 'reps': '6-8'});

    expect([for (final s in squat.sets) s.reps], ['6', '6', '6', '6']);
    expect(_kg(squat), [60, 70, 80, 80]);
  });

  test('a target weight alone keeps the reps of last time', () {
    expect([for (final s in _next('Squat', squat: {'weight': 85}).sets) s.reps], ['12', '10', '8']);
  });

  test('a target time is filled in for a timed exercise', () {
    expect([for (final s in _next('Plank', plank: {'seconds': 75}).sets) s.time], ['1:15', '1:15']);
  });
}

void _limits() {
  test('a set counts from 1 rep or 1 second up to what the server takes', () {
    const reps = {'0': false, '1': true, '999': true, '1000': false, '': false};
    expect({for (final r in reps.keys) r: SetDraft(reps: r).isDone(ExerciseMeasure.reps)}, reps);
    const time = {'0': false, '1': true, '16:39': true, '16:40': false};
    expect({for (final t in time.keys) t: SetDraft(time: t).isDone(ExerciseMeasure.time)}, time);
  });

  test('the first exercise that is not finished is the one the coach is taken to', () {
    final draft = SessionExercisesDraft(rows: [
      ExerciseRowDraft.fromReps(name: 'Squat', reps: '5'),
      ExerciseRowDraft(name: 'Lunge'),
      ExerciseRowDraft(name: 'Plank'),
    ]);

    expect(draft.firstInvalid?.name, 'Lunge');
  });

  test('one exercise written is something to lose, even beside empty ones', () {
    final draft = SessionExercisesDraft(rows: [ExerciseRowDraft(), ExerciseRowDraft(name: 'Squat')]);

    expect((draft.nothingToLose, draft.canClear), (false, true));
  });

  test('a long plan day title is cut to what the server keeps as the day', () {
    PlanDayModel day(String title) => PlanDayModel(title: title);
    final exact = 'ا' * 40;

    expect(SessionExercisesDraft.planDayLabel(day(exact), true), exact);
    expect(SessionExercisesDraft.planDayLabel(day('${exact}ب'), true), exact);
  });

  test('a target of sets only, or reps only, is saved as a target', () {
    expect(ExerciseRowDraft(targetSets: 4).hasTarget, isTrue);
    expect(ExerciseRowDraft(targetReps: '8').hasTarget, isTrue);
    expect(ExerciseRowDraft().hasTarget, isFalse);
  });
}
