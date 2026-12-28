import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/exercise_matcher.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_exercises.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_sets.dart';

import 'exercise_library_fixture.dart';

/// Reports as coaches type or shorten them. A wrong number here is saved as what the member lifted.
final _matcher = ExerciseMatcher(seededLibrary);

ReportExercises _read(String text) => ReportExercises.read(text, _matcher);

/// "10@60 10@60 (check)": the sets of one exercise, and whether the coach is asked to look again.
String _sets(ReportedExercise exercise) =>
    '${exercise.sets.sets.map(_set).join(' ')}${exercise.numbersNeedCheck ? ' (check)' : ''}';

String _set(ReportedSet s) {
  final done = s.seconds == null ? '${s.reps ?? '?'}' : '${s.seconds}s';
  return s.weight == null ? done : '$done@${s.weight.toString().replaceFirst(RegExp(r'\.0$'), '')}';
}

void _reads(String about, Map<String, List<String>> reports) => group(about, () {
      reports.forEach((text, sets) => test(text, () => expect(_read(text).exercises.map(_sets), sets)));
    });

void _weights() {
  _reads('plates on the bar are not kilos', {
    'سكوات 3 في 10 ب 2 طارة': ['10 10 10 (check)'],
    'سكوات 3 في 10 ب 2 طارة 20': ['10 10 10 (check)'],
    'سكوات 3 في 10 ب 2 طارة 20 كيلو وليج بريس 3 في 12': ['10 10 10 (check)', '12 12 12'],
    'سكوات 3 في 10 بطارتين': ['10 10 10 (check)'],
    'سكوات 3 في 10 بطارة 20 كل ناحية': ['10 10 10 (check)'],
    'سكوات بطارتين 3 في 10': ['10 10 10'],
  });
  _reads('halves and quarters of a kilo are kept', {
    'باي 2 في 12 ب سبعة ونصف': ['12@7.5 12@7.5'],
    'باي 2 في 12 ب 7 كيلو ونصف': ['12@7.5 12@7.5'],
    'باي 2 في 12 ب 6 وربع': ['12@6.25 12@6.25'],
    'باي 2 في 12 ب 11 كيلو وربع': ['12@11.25 12@11.25'],
    '60 كيلو ونص 2 في 10 سكوات': ['10@60.5 10@60.5'],
    'سكوات 2 في 10 وربع ساعة عجلة': ['10 10', '900s'],
  });
  _reads('a weight said before the sets keeps its warning', {
    'سكوات من 50 ل 60 كيلو 2 في 10': ['10@50 10@50 (check)'],
    'سكوات 132 باوند 2 في 10': ['10@60 10@60 (check)'],
  });
  _reads('hundreds said one after the other are weights of their own', {
    'سكوات مجموعتين في خمسة مية مية وعشرين كيلو': ['5@100 5@120'],
  });
}

void _setsAndReps() {
  _reads('sets and reps said with nothing between them', {
    'سكوات تلاتة عشرة بستين': ['10@60 10@60 10@60 (check)'],
    'سكوات تلاتة خمسة بمية': ['5@100 5@100 5@100 (check)'],
    'سكوات 3 12 10 8 ب 60': ['12@60 10@60 8@60 (check)'],
    'سكوات 5 8 ب 100 و80': ['5@100 8@80'],
    'سكوات 3 و 10 و 12': ['3 10 12'],
    'كرانشز عشرين وعشرين وعشرين': ['20 20 20'],
  });
  _reads('kilos and reps with a times sign', {
    'دمبل بريس 3 في 10 في 20': ['10@20 10@20 10@20'],
    'دمبل بريس 10 في 25': ['10@25 (check)'],
    'سكوات 100 في 5': ['5@100 (check)'],
    'سكوات 25x5x5': ['5@25 5@25 5@25 5@25 5@25 (check)'],
    'بنش بريس 3 مجموعات × 12 × 40 كجم': ['12@40 12@40 12@40'],
    'بنش بريس 3 مجموعات × 12 عدة × 40': ['12@40 12@40 12@40'],
  });
  _reads('a weight for each set', {
    'بنش بريس 3 مجموعات 10 عدات 60 كيلو 65 كيلو 70 كيلو': ['10@60 10@65 10@70'],
    'بنش بريس 3 مجموعات، 60 كيلو في 10': ['10@60 10@60 10@60'],
    'ليج بريس 2 في 10 ب 500 كيلو': ['10@500 10@500'],
  });
}

void _typed() {
  _reads('typed lists', {
    '1- سكوات 2 في 10 ب 60\n2- بنش بريس 2 في 8 ب 50': ['10@60 10@60', '8@50 8@50'],
    '١. سكوات ٢ في ١٠ ب ٦٠ ٢. بنش بريس ٢ في ٨ ب ٥٠': ['10@60 10@60', '8@50 8@50'],
    'تمرين النهارده:\n1) سكوات 2x10x60\n2) باي 2x12x10': ['10@60 10@60', '12@10 12@10'],
    'سكوات مجموعة 1: 12 عدة ب 40، مجموعة 2: 10 عدات ب 50': ['12@40 10@50 (check)'],
  });
  _reads('typed signs', {
    'بنش 40/12 50/10 60/8': ['12@40 10@50 8@60 (check)'],
    'بنش 12/10/8': ['12 10 8'],
    'سكوات 2 × 5 - 100 كجم': ['5@100 5@100'],
    'سكوات 2 × 8 - 12 ب 60': ['8@60 8@60 (check)'],
  });
  _reads('times', {
    'بلانك 2 في 1:30': ['90s 90s'],
    'مشاية 10:00 دقايق': ['600s'],
    'بلانك 2 في دقيقة ونصف': ['90s 90s'],
    'بلانك نصف دقيقة 2 مرات': ['30s 30s'],
    'بلانك 2 في 45 ث': ['45s 45s'],
  });
}

void _whatTheCoachSees() => group('what the coach is shown', () {
      test('a bar or a dumbbell alone is no exercise: it is in a dozen of them', () {
        for (final said in ['دمبل', 'كيبل', 'سميث', 'بالبار']) {
          final exercise = _read('$said 3 في 10 ب 12').exercises.single;
          expect((exercise.library, exercise.name), (null, said), reason: said);
        }
      });

      test('the words shown beside the numbers reach to the last of them', () {
        final squat = _read('سكوات 3 في 10 ب 60 وآخر مجموعة 8 ب 70. وليج بريس').exercises.first;
        expect(squat.heard, 'سكوات 3 في 10 ب 60 وآخر مجموعة 8 ب 70');
      });

      test('the words of a numbered item are the coach\'s own', () {
        final heard = _read('1- سكوات 3 في 10 ب 60\n2- بنش بريس 60/8').exercises.map((e) => e.heard);
        expect(heard, ['سكوات 3 في 10 ب 60', 'بنش بريس 60/8']);
      });
    });

void main() {
  _weights();
  _setsAndReps();
  _typed();
  _whatTheCoachSees();
}
