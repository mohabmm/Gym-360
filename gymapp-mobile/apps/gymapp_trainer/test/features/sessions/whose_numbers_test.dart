import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/exercise_matcher.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_exercises.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_sets.dart';

import 'exercise_library_fixture.dart';

/// Several exercises in one breath: each has to keep the numbers the coach said for it.
final _matcher = ExerciseMatcher(seededLibrary);

const _names = {
  'Barbell Bench Press': 'bench',
  'Barbell Back Squat': 'squat',
  'Leg Press': 'leg press',
  'Lying Leg Curl Machine': 'leg curl',
  'Leg Extension Machine': 'leg extension',
  'Dumbbell Fly': 'fly',
  'Treadmill Walking': 'walking',
  'Stationary Bike': 'bike',
};

/// "bench 3x10@60" for equal sets, "bench 10@60 8@70" for others, with "?" when the coach is asked to look.
String _line(ReportedExercise e) {
  final sets = e.sets.sets.map(_set).toList();
  final all = sets.toSet().length == 1 && sets.length > 1 ? '${sets.length}x${sets.first}' : sets.join(' ');
  return [_names[e.name] ?? e.name, if (all.isNotEmpty) all, if (e.numbersNeedCheck) '?'].join(' ');
}

String _set(ReportedSet s) {
  final done = s.seconds == null ? '${s.reps ?? '-'}' : '${s.seconds}s';
  return s.weight == null ? done : '$done@${s.weight!.round()}';
}

void _reads(String about, Map<String, List<String>> reports) => group(about, () {
      reports.forEach((text, lines) => test(text, () {
            expect(ReportExercises.read(text, _matcher).exercises.map(_line), lines);
          }));
    });

const _three = ['bench 3x10@60', 'squat 3x8@80', 'leg press 3x12@120'];

void _anyOrder() {
  _reads('the name first, or last, with or without commas', {
    'بنش بريس 3 في 10 ب 60 سكوات 3 في 8 ب 80 ليج بريس 3 في 12 ب 120': _three,
    'بنش بريس 60 كيلو 3 في 10 سكوات 80 كيلو 3 في 8 ليج بريس 120 كيلو 3 في 12': _three,
    'بنش بريس 3 في 10 60 كيلو سكوات 3 في 8 80 كيلو ليج بريس 3 في 12 120 كيلو': _three,
    '60 كيلو 3 في 10 بنش بريس 80 كيلو 3 في 8 سكوات 120 كيلو 3 في 12 ليج بريس': _three,
    '3 في 10 60 كيلو بنش بريس 3 في 8 80 كيلو سكوات 3 في 12 120 كيلو ليج بريس': _three,
    '3 في 10 بنش بريس ب 60، 3 في 8 سكوات ب 80، 3 في 12 ليج بريس ب 120': _three,
    '3 مجموعات بنش بريس 10 عدات 60 كيلو، 3 مجموعات سكوات 8 عدات 80 كيلو، 3 مجموعات ليج بريس 12 عدة 120 كيلو': _three,
    '60 كيلو بنش بريس 3 مجموعات كل مجموعة 10، 80 كيلو سكوات 3 مجموعات كل مجموعة 8': ['bench 3x10@60', 'squat 3x8@80'],
    'بنش بريس، 3 مجموعات، 10 عدات، 60 كيلو. سكوات، 3 مجموعات، 8 عدات، 80 كيلو.': ['bench 3x10@60', 'squat 3x8@80'],
    'بنش بريس. 3 في 10. سكوات. 3 في 8.': ['bench 3x10', 'squat 3x8'],
    'ب 60 كيلو بنش بريس 3 في 10': ['bench 3x10@60'],
  });
  _reads('the coach changes the order in the middle', {
    'بنش بريس 3 في 10، 3 في 8 سكوات، 3 في 12 ليج بريس': ['bench 3x10', 'squat 3x8', 'leg press 3x12'],
    'بنش بريس 3 في 10 3 في 8 سكوات': ['bench 3x10', 'squat 3x8'],
    '3 في 10 بنش بريس سكوات 3 في 8': ['bench 3x10', 'squat 3x8'],
    'سكوات 3 في 10 ب 60 كيلو، 80 كيلو ليج بريس 3 في 12': ['squat 3x10@60', 'leg press 3x12@80'],
  });
  _reads('two rounds of one exercise stay with it', {
    'بنش بريس 3 في 10 ب 60، 3 في 8 ب 70، سكوات 3 في 12 ب 80': ['bench 10@60 10@60 10@60 8@70 8@70 8@70 ?', 'squat 3x12@80'],
    'بنش بريس 3 في 10 40 كيلو، 50 كيلو، 60 كيلو، سكوات 3 في 8': ['bench 10@40 10@50 10@60', 'squat 3x8'],
  });
}

void _betweenTheNumbers() {
  _reads('times and rest', {
    '10 دقايق مشاية، سكوات 3 في 10 ب 60، 10 دقايق عجلة': ['walking 600s', 'squat 3x10@60', 'bike 600s'],
    'سكوات 3 في 10. بلانك دقيقة. ليج بريس 3 في 12.': ['squat 3x10', 'Plank 60s', 'leg press 3x12'],
    'سكوات 3 في 10 بلانك 30 ثانية ليج بريس 3 في 12': ['squat 3x10', 'Plank 30s', 'leg press 3x12'],
    'سكوات 3 في 10 راحة دقيقة. ليج بريس 3 في 12 راحة دقيقتين': ['squat 3x10 ?', 'leg press 3x12 ?'],
  });
  _reads('a remark takes no numbers', {
    'بنش بريس 3 في 10 الاداء كويس جدا سكوات 3 في 8': ['bench 3x10', 'squat 3x8'],
    'بنش بريس الاداء كويس 3 في 10، سكوات 3 في 8': ['bench 3x10', 'squat 3x8'],
    'بنش بريس 3 في 10 ب 60، الظهر كان تعبان شوية، سكوات 3 في 8 ب 80': ['bench 3x10@60', 'squat 3x8@80'],
  });
  _reads('two names said together, even with no comma, are two exercises', {
    'سكوات ليج بريس 3 في 12': ['squat 3x12 ?', 'leg press 3x12 ?'],
    'ليج اكستنشن ليج كيرل سوبر سيت 3 في 15': ['leg extension 3x15 ?', 'leg curl 3x15 ?'],
    'بنش بريس تفتيح 3 في 12': ['bench 3x12 ?', 'fly 3x12 ?'],
    'بنش بريس مايل دمبل 3 في 12': ['Incline Dumbbell Bench Press 3x12'],
    'سكوات سميث ماشين 3 في 12': ['Smith Machine Squat 3x12'],
  });
  _reads('numbers said once for the rest', {
    'بنش بريس وسكوات، كل تمرين 3 في 12': ['bench 3x12', 'squat 3x12'],
    'بنش بريس 4 في 8، سكوات، ليج بريس، باقي التمارين 3 في 10': ['bench 4x8', 'squat 3x10 ?', 'leg press 3x10 ?'],
    'بنش بريس، سكوات، التمارين كلها كانت 3 في 10': ['bench 3x10', 'squat 3x10'],
  });
  _reads('what was not done, or is for next time, leaves the rest as it was', {
    'هاك سكوات 4 في 12 من غير حزام، ليج بريس 3 في 10': ['Hack Squat Machine 4x12', 'leg press 3x10'],
    'مش عملنا بنش، عملنا سكوات 3 في 10': ['squat 3x10'],
    'سكوات 3 في 10، المرة الجاية سكوات 4 في 8 ب 70. النهارده كمان ليج بريس 3 في 12': ['squat 3x10', 'leg press 3x12'],
    'سكوات 3 في 10. المرة الجاية بنش. وبعدها لعبنا ليج بريس 3 في 12': ['squat 3x10', 'leg press 3x12'],
    'سكوات 3 في 10، بس معلش الوزن خفيف': ['squat 3x10'],
  });
  _reads('an exercise said without numbers is kept, and its neighbour keeps its own', {
    'سكوات، ليج بريس 3 في 12': ['squat', 'leg press 3x12'],
    'سكوات 3 في 10 وليج بريس': ['squat 3x10 ?', 'leg press ?'],
  });
}

void main() {
  _anyOrder();
  _betweenTheNumbers();

  test('a whole session as a coach tells it', () {
    final read = ReportExercises.read(
        'النهارده لعبنا رجل، بدأنا بسكوات 4 مجموعات أول مجموعة 12 عدة على 40 كيلو وبعد كده 10 على 60 و8 على 70 و6 على 80، '
        'وبعدين ليج بريس 3 في 12 على 120، وليج اكستنشن وليج كيرل 3 في 15 سوبر سيت، وختمنا بسمانة 4 في 20. '
        'المرة الجاية هنزود السكوات ل 85',
        _matcher);
    expect(read.exercises.map(_line), [
      'squat 12@40 10@60 8@70 6@80 ?',
      'leg press 3x12@120',
      'leg extension 3x15 ?',
      'leg curl 3x15 ?',
      'Standing Calf Raise (Machine) 4x20',
    ]);
    expect(read.leftOut.map((l) => (l.text, l.reason)), [
      ('المرة الجاية هنزود السكوات ل 85', LeftOutReason.nextSession),
      ('رجل', LeftOutReason.notUnderstood),
      ('سوبر سيت', LeftOutReason.notUnderstood),
    ]);
  });
}
