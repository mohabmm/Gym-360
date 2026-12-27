import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/plans/data/plan_draft.dart';

/// What the coach wrote in a plan must still be in it after the plan is opened and saved again.
PlanExerciseModel _squat({String key = '', String reps = '8', int? rest = 60, double? kg, double? rpe, String? notes, String? video}) =>
    PlanExerciseModel(
        key: key, name: 'Squat', sets: 3, reps: reps, restSeconds: rest, targetWeightKg: kg, rpe: rpe, notes: notes, videoUrl: video);

/// A plan of one leg day a week: week 1 as [first], week 2 as [second].
PlanDocumentModel _twoWeeks(PlanExerciseModel first, PlanExerciseModel second, {String? secondTitleAr}) =>
    PlanDocumentModel(weeks: [
      PlanWeekModel(week: 1, days: [PlanDayModel(key: 'w1-legs', title: 'Legs', exercises: [first])]),
      PlanWeekModel(week: 2, days: [PlanDayModel(key: 'w2-legs', title: 'Legs', titleAr: secondTitleAr, exercises: [second])]),
    ]);

/// The weeks as they are sent when the coach opens [doc] and presses Save without a change.
List<PlanWeekModel> _savedUntouched(PlanDocumentModel doc) {
  final json = PlanDraft.fromDocument(doc, name: 'P').toContentJson();
  expect(json['repeatWeekOneForWeeks'], isNull, reason: 'week 1 must not be written over week 2');
  return PlanDocumentModel.fromJson(Map<String, dynamic>.from(json['document'] as Map)).weeks;
}

PlanDraft _validDraft() => PlanDraft.fromDocument(_twoWeeks(_squat(), _squat()), name: 'P');

void main() {
  _openAndSave();
  _readyToSave();
  _names();
}

void _openAndSave() {
  group('opening and saving a plan keeps what is different in week 2:', () {
    final weekTwo = <String, PlanExerciseModel>{
      'a shorter rest': _squat(rest: 45),
      'a harder effort (RPE)': _squat(rpe: 9),
      'a note': _squat(notes: 'pause at the bottom'),
      'a video': _squat(video: 'https://video.test/squat'),
      'more weight': _squat(kg: 60),
      'fewer reps': _squat(reps: '5'),
    };
    for (final MapEntry(key: what, value: exercise) in weekTwo.entries) {
      test(what, () {
        final saved = _savedUntouched(_twoWeeks(_squat(), exercise));

        expect(saved, hasLength(2));
        expect(saved[1].days.single.exercises.single.toJson(), exercise.toJson());
      });
    }

    test('an Arabic day name', () {
      final saved = _savedUntouched(_twoWeeks(_squat(), _squat(), secondTitleAr: 'رجل تقيلة'));

      expect(saved[1].days.single.titleAr, 'رجل تقيلة');
    });

    test('three weeks where only the last one is different', () {
      final doc = _twoWeeks(_squat(), _squat());
      final saved = _savedUntouched(PlanDocumentModel(weeks: [
        ...doc.weeks,
        PlanWeekModel(week: 3, days: [PlanDayModel(title: 'Legs', exercises: [_squat(rpe: 10)])]),
      ]));

      expect([for (final w in saved) w.week], [1, 2, 3]);
      expect(saved[2].days.single.exercises.single.rpe, 10);
    });
  });

  test('weeks that differ only in the keys the server gave them, or an empty note, are the same week', () {
    final draft = PlanDraft.fromDocument(_twoWeeks(_squat(key: 'a'), _squat(key: 'b', notes: '')), name: 'P');

    expect(draft.sameEveryWeek, isTrue);
    expect(draft.toContentJson()['repeatWeekOneForWeeks'], 2);
  });

  test("an exercise's note, video, effort and rest come back when the plan is edited", () {
    const video = 'https://video.test/squat';
    final draft = ExerciseDraft.from(_squat(rest: 120, rpe: 8, notes: 'slow', video: video));

    expect((draft.restSeconds, draft.rpe, draft.notes, draft.videoUrl), (120, 8, 'slow', video));
  });
}

void _readyToSave() {
  group('a plan is not ready to give to a client while', () {
    final broken = <String, void Function(PlanDraft)>{
      'an exercise has no name': (d) => d.firstWeek.single.exercises.single.name = '  ',
      'an exercise has no sets': (d) => d.firstWeek.single.exercises.single.sets = 0,
      'a timed exercise has no time': (d) => d.firstWeek.single.exercises.single.seconds = 0,
      'a later week has an empty day': (d) => (d..splitWeeks()).weeks[1].add(DayDraft(title: 'Rest')),
      'a later week has no days': (d) => (d..splitWeeks()).weeks[1].clear(),
      'it has no name': (d) => d.name = ' ',
    };
    for (final MapEntry(key: why, value: breakIt) in broken.entries) {
      test(why, () {
        final draft = _validDraft();
        expect(draft.isValid, isTrue);

        breakIt(draft);

        expect(draft.isValid, isFalse);
      });
    }

    test('one set, or one second, is enough', () {
      expect(ExerciseDraft(name: 'Deadlift', sets: 1).isValid, isTrue);
      expect(ExerciseDraft(name: 'Plank', seconds: 1).isValid, isTrue);
    });
  });

  test('a week-by-week program given as a one-week plan is week 1 only', () {
    final draft = PlanDraft.fromDocument(_twoWeeks(_squat(), _squat(rpe: 9)), name: 'P')..limitTo(PlanLimit.weekPlan);

    final json = draft.toContentJson();
    expect(json['repeatWeekOneForWeeks'], 1);
    expect((json['document'] as Map)['weeks'], hasLength(1));
  });
}

void _names() {
  test("the coach's own goal is sent with a free-text goal, and never with a ready one", () {
    final draft = PlanDraft.fromDocument(_twoWeeks(_squat(), _squat()), name: 'P', goal: PlanGoal.other, goalText: ' فرح اختي ');
    expect(draft.toContentJson()['goalText'], 'فرح اختي');

    draft.goal = PlanGoal.fatLoss;
    expect(draft.toContentJson()['goalText'], isNull);
  });

  test("the plan's Arabic name is kept, and a blank one is not sent as a name", () {
    final doc = _twoWeeks(_squat(), _squat());
    expect(PlanDraft.fromDocument(doc, name: 'Legs', nameAr: 'خطة رجل').toContentJson()['nameAr'], 'خطة رجل');
    expect(PlanDraft.fromDocument(doc, name: 'Legs', nameAr: '  ').toContentJson()['nameAr'], isNull);
  });

  test('an unnamed day that has an Arabic name keeps it instead of becoming «اليوم ١»', () {
    final draft = PlanDraft(weeks: [
      [DayDraft(titleAr: 'صدر')]
    ])
      ..nameUnnamedDays(isArabic: true);

    expect((draft.firstWeek.single.title, draft.firstWeek.single.titleAr), ('صدر', 'صدر'));
  });
}
