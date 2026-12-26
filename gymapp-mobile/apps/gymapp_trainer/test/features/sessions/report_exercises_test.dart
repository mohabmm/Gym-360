import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/exercise_matcher.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_exercises.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_sets.dart';

import 'exercise_library_fixture.dart';

final _matcher = ExerciseMatcher(seededLibrary);

ReportExercises _read(String text) => ReportExercises.read(text, _matcher);

/// "Lat Pulldown: 20 20 20" or "Leg Press: 12@100 12@100"; "?" where a set's reps were not said.
String _line(ReportedExercise e) => '${e.name}: ${e.sets.sets.map(_set).join(' ')}';

String _set(ReportedSet s) {
  final done = s.seconds == null ? '${s.reps ?? '?'}' : '${s.seconds}s';
  final kg = s.weight;
  return kg == null ? done : '$done@${kg == kg.roundToDouble() ? kg.round() : kg}';
}

void _expectRead(String text, List<String> lines) => test(text, () {
      expect(_read(text).exercises.map(_line).toList(), lines);
    });

/// What the coach said first in the "same as before" tests, and how it is read.
const _before = 'ليج اكستنشن 3 في 12 على 40 كيلو';
const _extension = 'Leg Extension Machine: 12@40 12@40 12@40';
const _legCurlNoNumbers = 'Lying Leg Curl Machine: ';

/// [said] after [_before] gives [row] as the second exercise, marked for the coach to check: its
/// numbers were never said for it. The exercise they came from stays unmarked.
void _expectCopied(String said, String row) => test(said, () {
      final read = _read('$_before، $said');
      expect(read.exercises.map(_line).take(2), [_extension, row]);
      expect(read.exercises.map((e) => e.numbersNeedCheck).take(2), [false, true]);
      expect(read.leftOut.map((l) => l.text), isEmpty);
    });

/// Only the first exercise of [text] has numbers: nothing was copied onto what came after it.
void _expectNothingCopied(String text, String first) => test(text, () {
      final read = _read(text);
      expect(_line(read.exercises.first), first);
      expect(read.exercises.skip(1).expand((e) => e.sets.sets), isEmpty);
    });

void _sameAsBeforeTests() {
  group('an exercise said to be like the one before it takes its numbers', () {
    for (final same in const [
      'زيها', 'زيه', 'زيهم', 'زي اللي قبله', 'زي اللي قبلها', 'زي ما هو', 'نفس الأرقام', 'نفس الارقام', 'نفس الكلام', //
      'نفس الحاجة', 'نفس الحاجه', 'نفس النظام', 'نفسه', 'نفسها', 'برضه كده', 'برضو كده', 'كده برضه', 'هو هو', 'سيم', //
      'same', 'وزيها', 'زيها بالظبط', 'نفسه بالظبط',
    ]) {
      _expectCopied('ليج كيرل $same', 'Lying Leg Curl Machine: 12@40 12@40 12@40');
    }

    _expectRead('$_before، ليج كيرل، زيها، سكوات 4 في 8',
        [_extension, 'Lying Leg Curl Machine: 12@40 12@40 12@40', 'Barbell Back Squat: 8 8 8 8']);
    _expectRead('$_before. ونفس الكلام ليج كيرل، سكوات 4 في 8',
        [_extension, 'Lying Leg Curl Machine: 12@40 12@40 12@40', 'Barbell Back Squat: 8 8 8 8']);
    _expectRead('$_before، ليج كيرل زيها، سكوات نفسه',
        [_extension, 'Lying Leg Curl Machine: 12@40 12@40 12@40', 'Barbell Back Squat: 12@40 12@40 12@40']);
    _expectRead('$_before، سكوات وليج بريس زيهم',
        [_extension, 'Barbell Back Squat: 12@40 12@40 12@40', 'Leg Press: 12@40 12@40 12@40']);
    _expectRead('بلانك 3 مجموعات 30 ثانية، سايد بلانك زيها', ['Plank: 30s 30s 30s', 'Side Plank: 30s 30s 30s']);
    _expectRead('bench press 3x10 60kg, squat same',
        ['Barbell Bench Press: 10@60 10@60 10@60', 'Barbell Back Squat: 10@60 10@60 10@60']);

    group('numbers said for the exercise itself are never replaced', () {
      _expectRead('$_before، ليج كيرل 4 في 10 زيها', [_extension, 'Lying Leg Curl Machine: 10 10 10 10']);
      _expectRead('بنش بريس 3 في 10 بستين كيلو، بوش اب 3 في 15، وبعد كده برضه ليج كيرل 3 في 10',
          ['Barbell Bench Press: 10@60 10@60 10@60', 'Push-Ups: 15 15 15', 'Lying Leg Curl Machine: 10 10 10']);
    });

    group('with nothing to take from, the exercise stays without numbers', () {
      _expectRead('ليج كيرل زيها', [_legCurlNoNumbers]);
      _expectRead('$_before، وبعد كده برضه ليج كيرل', [_extension, _legCurlNoNumbers]);
    });

    for (final lastSession in const [
      'زي المرة اللي فاتت',
      'نفس الوزن بتاع المرة اللي فاتت',
      'نفس الأرقام بتاعة المرة اللي فاتت',
      'نفس الأرقام اللي عملناها المرة اللي فاتت',
    ]) {
      test('"$lastSession" is about the last session, not the exercise before', () {
        final read = _read('$_before، ليج كيرل $lastSession');
        expect(read.exercises.map(_line), [_extension, _legCurlNoNumbers]);
        expect(read.leftOut.map((l) => (l.text, l.reason)), [('المرة اللي فاتت', LeftOutReason.notDone)]);
      });
    }

    test('the coach sees the words the numbers came from, and a remark is not turned into an exercise', () {
      expect(_read('$_before، ليج كيرل زيها').exercises.last.heard, 'ليج كيرل زيها');
      final remark = _read('$_before، الأداء كان زي ما هو');
      expect(remark.exercises.map(_line), [_extension]);
      expect(remark.leftOut.map((l) => l.text), ['الأداء كان زي ما هو']);
    });
  });
}

/// "Same weight", "same reps" and "like it but …" take only the part the coach spoke of.
void _copiedPartTests() {
  group('"نفس الوزن" takes the weight only', () {
    _expectCopied('ليج كيرل 4 في 10 نفس الوزن', 'Lying Leg Curl Machine: 10@40 10@40 10@40 10@40');
    _expectCopied('ليج كيرل بنفس الوزن 4 في 10', 'Lying Leg Curl Machine: 10@40 10@40 10@40 10@40');
  });

  group('"نفس العدات" takes the sets and reps, never the weight', () {
    for (final same in const [
      'نفس العدات', 'نفس العدد', 'نفس التكرارات', 'نفس المجموعات', 'نفس المجموعات والعدات', 'نفس العدات والمجموعات', //
      'same reps',
    ]) {
      _expectCopied('ليج كيرل $same', 'Lying Leg Curl Machine: 12 12 12');
    }
    _expectCopied('ليج كيرل نفس المجموعات والعدات على 30 كيلو', 'Lying Leg Curl Machine: 12@30 12@30 12@30');
    _expectCopied('ليج كيرل نفس العدات والمجموعات على 30 كيلو', 'Lying Leg Curl Machine: 12@30 12@30 12@30');

    test('"والعدات" is part of the same words, not an exercise of its own', () {
      expect(_read('$_before، ليج كيرل نفس المجموعات والعدات على 30 كيلو').exercises, hasLength(2));
    });
  });

  group('what the coach changes is kept, the rest is the exercise before', () {
    _expectCopied('ليج كيرل زيها بس 30 كيلو', 'Lying Leg Curl Machine: 12@30 12@30 12@30');
    _expectCopied('ليج كيرل زيها بس 15 عدة', 'Lying Leg Curl Machine: 15@40 15@40 15@40');
    _expectCopied('ليج كيرل نفس المجموعات بس 15 عدة', 'Lying Leg Curl Machine: 15 15 15');
    _expectCopied('ليج كيرل نفسه 30 كيلو', 'Lying Leg Curl Machine: 12@30 12@30 12@30');
    _expectCopied('ليج كيرل نفسه بس 30 كيلو', 'Lying Leg Curl Machine: 12@30 12@30 12@30');
  });
}

/// "نفسه" is also his breath and "زي ما هو" also "as he is": in a remark they copy nothing.
void _everydayWordTests() {
  group('everyday words that only sound like "same as before" copy nothing', () {
    const legPress = 'ليج بريس 3 في 12 على 120 كيلو';
    const read = 'Leg Press: 12@120 12@120 12@120';

    for (final remark in const [
      'سكوات وكان نفسه بيقطع', 'سكوات، نفسه قطع شوية', 'ليج كيرل، كان نفسه كويس', 'سكوات زي ما هو في الخطة', //
      'سكوات زي ما هو متعود', 'سكوات هو هو اللي بيتعبه', 'ليج كيرل، نفسه', 'نفسه، ليج كيرل', 'ليج كيرل، هو هو',
    ]) {
      _expectNothingCopied('$legPress، $remark', read);
    }
    _expectNothingCopied('leg press 3x12 120kg, squat at the same time was hard', read);
    _expectNothingCopied('leg press 3x12 120kg, squat the same day felt heavy', read);
    _expectNothingCopied('سكوات 3 في 10 بستين كيلو، نفسه كان كويس، ليج كيرل', 'Barbell Back Squat: 10@60 10@60 10@60');

    test('the remark stays visible and the exercise after it has no numbers', () {
      final result = _read('سكوات 3 في 10 بستين كيلو، نفسه كان كويس، ليج كيرل');
      expect(result.exercises.map(_line), ['Barbell Back Squat: 10@60 10@60 10@60', _legCurlNoNumbers]);
      expect(result.leftOut.map((l) => l.text), ['نفسه كان كويس']);
    });
  });
}

void main() {
  group('the real report from staging', () {
    const report = 'بنش بريس، 3 في 10 لات بول داون، 3 في 20 دونبل باي سيفس، 3 في 10.';

    test('numbers go to the exercise said before them, whatever the commas say', () {
      final read = _read(report);
      expect(read.exercises.map(_line), [
        'Barbell Bench Press: 10 10 10',
        'Lat Pulldown: 20 20 20',
        'Dumbbell Curl: 10 10 10',
      ]);
      expect(read.leftOut, isEmpty);
      expect(read.exercises.any((e) => e.numbersNeedCheck), isFalse);
    });

    test('a name that fits several exercises is marked, with the others to pick from', () {
      final bench = _read(report).exercises.first;
      expect(bench.certainty, NameMatch.likely);
      expect(bench.alternatives.map((a) => a.name), contains('Dumbbell Bench Press'));
      expect(bench.heard, 'بنش بريس، 3 في 10');
      expect(_read(report).exercises[1].certainty, NameMatch.sure);
    });
  });

  group('names before or after their numbers', () {
    _expectRead(
      'النهارده عملنا 3 في 10 بنش بريس، 3 في 10 لات بول داون، 3 في 20 دمبل بايسبس',
      ['Barbell Bench Press: 10 10 10', 'Lat Pulldown: 10 10 10', 'Dumbbell Curl: 20 20 20'],
    );
    _expectRead(
      'بنش بريس تلاتة في عشرة لات بول داون تلاتة في عشرين دمبل باي تلاتة في عشرة',
      ['Barbell Bench Press: 10 10 10', 'Lat Pulldown: 20 20 20', 'Dumbbell Curl: 10 10 10'],
    );
    _expectRead(
      '3 في 12 ليج بريس 100 كيلو، 3 في 15 ليج اكستنشن 40 كيلو',
      ['Leg Press: 12@100 12@100 12@100', 'Leg Extension Machine: 15@40 15@40 15@40'],
    );
    _expectRead(
      '60 كيلو بنش 3 في 10، 80 كيلو سكوات 3 في 8',
      ['Barbell Bench Press: 10@60 10@60 10@60', 'Barbell Back Squat: 8@80 8@80 8@80'],
    );
    _expectRead(
      'بنش بريس 3 في 10، لات بول داون 3 في 12، وعشر دقايق مشاية',
      ['Barbell Bench Press: 10 10 10', 'Lat Pulldown: 12 12 12', 'Treadmill Walking: 600s'],
    );
    _expectRead(
      'تلات مجموعات بنش بريس كل مجموعة 12 وتلات مجموعات سكوات كل مجموعة 10',
      ['Barbell Bench Press: 12 12 12', 'Barbell Back Squat: 10 10 10'],
    );
  });

  group('how coaches say numbers', () {
    _expectRead('بنش بريس تلات مجموعات في عشرة بستين كيلو', ['Barbell Bench Press: 10@60 10@60 10@60']);
    _expectRead('شولدر بريس 4 مجموعات 12 10 8 6', ['Dumbbell Shoulder Press: 12 10 8 6']);
    _expectRead('هامر كيرل تلاتة في عشرة بخمسة وعشرين', ['Hammer Curl: 10@25 10@25 10@25']);
    _expectRead('بنش بريس اتنين وستين ونص كيلو 3 في 8', ['Barbell Bench Press: 8@62.5 8@62.5 8@62.5']);
    _expectRead('بلانك 3 مجموعات 30 ثانية وكرانش 3 في 20', ['Plank: 30s 30s 30s', 'Crunches: 20 20 20']);
    _expectRead('بلانك دقيقة ونص', ['Plank: 90s']);
    _expectRead('3x10 bench press, 3x12 lat pulldown 50kg',
        ['Barbell Bench Press: 10 10 10', 'Lat Pulldown: 12@50 12@50 12@50']);
    _expectRead('سكوات ٤ في ١٠ على ١٠٠ كيلو', ['Barbell Back Squat: 10@100 10@100 10@100 10@100']);
    _expectRead('بنش بريس 60 كيلو 12 عدة، 70 كيلو 10 عدات، 80 كيلو 6 عدات', ['Barbell Bench Press: 12@60 10@70 6@80']);
    _expectRead('بنش بريس 3 مجموعات، أول مجموعة 12 وتاني مجموعة 10 وتالت مجموعة 8', ['Barbell Bench Press: 12 10 8']);

    test('"12 في 3" is read as 3 sets of 12 and marked', () {
      final row = _read('باي 12 في 3').exercises.single;
      expect(_line(row), 'Dumbbell Curl: 12 12 12');
      expect(row.numbersNeedCheck, isTrue);
    });

    test('a different last set is kept and marked', () {
      final row = _read('بنش بريس 3 في 10 بس آخر مجموعة عملها 8').exercises.single;
      expect(_line(row), 'Barbell Bench Press: 10 10 8');
      expect(row.numbersNeedCheck, isTrue);
    });
  });

  group('numbers said once for several exercises', () {
    void expectShared(String text, List<String> lines, {required bool marked}) => test(text, () {
          final read = _read(text);
          expect(read.exercises.map(_line).toList(), lines);
          expect(read.exercises.map((e) => e.numbersNeedCheck).toSet(), {marked});
          expect(read.leftOut.map((l) => l.text), isEmpty);
        });

    expectShared('بنش بريس مع بوش اب 3 في 12', ['Barbell Bench Press: 12 12 12', 'Push-Ups: 12 12 12'], marked: true);
    expectShared('عملنا سوبر سيت بنش بريس مع بوش اب 3 في 12', ['Barbell Bench Press: 12 12 12', 'Push-Ups: 12 12 12'],
        marked: true);
    expectShared('3 في 12 بنش بريس مع بوش اب', ['Barbell Bench Press: 12 12 12', 'Push-Ups: 12 12 12'], marked: true);
    expectShared('بنش بريس وسكوات 3 في 10', ['Barbell Bench Press: 10 10 10', 'Barbell Back Squat: 10 10 10'],
        marked: true);
    expectShared('باي وتراي 3 في 12', ['Dumbbell Curl: 12 12 12', 'Tricep Rope Pushdown: 12 12 12'], marked: true);
    expectShared('بنش بريس، سكوات، لات بول داون، كلهم 3 في 12',
        ['Barbell Bench Press: 12 12 12', 'Barbell Back Squat: 12 12 12', 'Lat Pulldown: 12 12 12'],
        marked: false);
    expectShared('بنش بريس وسكوات ولات بول داون كلهم تلاتة في اتناشر بعشرين كيلو',
        [
          'Barbell Bench Press: 12@20 12@20 12@20',
          'Barbell Back Squat: 12@20 12@20 12@20',
          'Lat Pulldown: 12@20 12@20 12@20',
        ],
        marked: false);
    expectShared('بنش بريس 60 كيلو، سكوات 100 كيلو، كل التمارين 3 في 8',
        ['Barbell Bench Press: 8@60 8@60 8@60', 'Barbell Back Squat: 8@100 8@100 8@100'],
        marked: false);
    expectShared('كلهم 3 في 12: بنش بريس، سكوات', ['Barbell Bench Press: 12 12 12', 'Barbell Back Squat: 12 12 12'],
        marked: true);
    expectShared('بنش بريس، سكوات 3 في 12 كلهم', ['Barbell Bench Press: 12 12 12', 'Barbell Back Squat: 12 12 12'],
        marked: true);

    test('the weight stays with the exercise it was said next to', () {
      expect(_read('بنش بريس مع تفتيح 3 في 12 بعشرين كيلو').exercises.map(_line),
          ['Barbell Bench Press: 12 12 12', 'Dumbbell Fly: 12@20 12@20 12@20']);
    });

    test('an exercise with its own numbers keeps them, and the rest are marked', () {
      final read = _read('بنش بريس 4 في 8، سكوات ولات بول داون كلهم 3 في 12، ليج بريس 4 في 10');
      expect(read.exercises.map(_line), [
        'Barbell Bench Press: 8 8 8 8',
        'Barbell Back Squat: 12 12 12',
        'Lat Pulldown: 12 12 12',
        'Leg Press: 10 10 10 10',
      ]);
      expect(read.exercises.map((e) => e.numbersNeedCheck), [false, true, true, false]);
    });

    test('joined exercises do not take the numbers of the one before them', () {
      expect(_read('سكوات 3 في 10، بنش بريس مع بوش اب 3 في 12').exercises.map(_line),
          ['Barbell Back Squat: 10 10 10', 'Barbell Bench Press: 12 12 12', 'Push-Ups: 12 12 12']);
    });

    test('numbers for all with no exercise waiting stay visible', () {
      final read = _read('بنش بريس 3 في 10، سكوات 3 في 10، كلهم 3 في 10');
      expect(read.exercises, hasLength(2));
      expect(read.leftOut.map((l) => l.text), ['كلهم 3 في 10']);
    });

    test('"كلها 12" is about the sets of one exercise', () {
      expect(_read('بنش بريس 3 في 10، سكوات 3 مجموعات كلها 12').exercises.first.sets.sets, hasLength(3));
    });

    test('the coach sees both the name and where its numbers came from', () {
      expect(_read('بنش بريس، سكوات، كلهم 3 في 12').exercises.first.heard, 'بنش بريس … كلهم 3 في 12');
    });
  });

  _sameAsBeforeTests();
  _copiedPartTests();
  _everydayWordTests();

  group('what is not an exercise done today stays visible and is never turned into one', () {
    void expectLeftOut(String text, String part, LeftOutReason reason) => test(text, () {
          final match = _read(text).leftOut.where((l) => l.text.contains(part));
          expect(match.map((l) => l.reason), [reason]);
        });

    expectLeftOut('سكوات 3 في 10 بستين كيلو، المرة الجاية ٦٥', '٦٥', LeftOutReason.nextSession);
    expectLeftOut('معملناش سكوات عشان ركبته بتوجعه، عملنا ليج بريس 4 في 12', 'سكوات', LeftOutReason.notDone);
    expectLeftOut('20 دقيقة مشاية وبعدها بوش اب 3 في 15', '20 دقيقة مشاية', LeftOutReason.tooLong);
    expectLeftOut('الأداء كان ممتاز النهارده', 'الأداء', LeftOutReason.notUnderstood);

    test('next time\'s plan does not change today\'s sets', () {
      final read = _read('سكوات 3 في 10 بستين كيلو، المرة الجاية نزود ونلعب بنش 4 في 8');
      expect(read.exercises.map(_line), ['Barbell Back Squat: 10@60 10@60 10@60']);
    });
  });

  group('not understood is shown, not guessed', () {
    test('an unknown name keeps the coach\'s words', () {
      final row = _read('زحليقة الفيل 3 في 10، بنش بريس 3 في 10').exercises.first;
      expect((row.name, row.certainty, row.library), ('زحليقة الفيل', NameMatch.none, null));
      expect(_line(row), 'زحليقة الفيل: 10 10 10');
    });

    test('missing reps stay empty', () {
      expect(_line(_read('سكوات 3 مجموعات على 60 كيلو').exercises.single), 'Barbell Back Squat: ?@60 ?@60 ?@60');
    });

    test('an exercise said without numbers is kept without sets', () {
      final read = _read('بنش بريس 3 في 10 وبعدين لات بول داون');
      expect(read.exercises.map(_line), ['Barbell Bench Press: 10 10 10', 'Lat Pulldown: ']);
    });

    test('numbers without any name are kept with an empty name', () {
      expect(_read('3 في 10').exercises.map(_line), [': 10 10 10']);
    });

    test('with no library every name is unknown but the numbers are read', () {
      final row = ReportExercises.read('بنش بريس 3 في 10', ExerciseMatcher(const [])).exercises.single;
      expect((row.name, row.certainty), ('بنش بريس', NameMatch.none));
      expect(row.sets.sets, hasLength(3));
    });
  });

  test("the gym's own exercises are matched too", () {
    final matcher = ExerciseMatcher([...seededLibrary, const LibraryName(name: 'تمرين الشنطة الرملية')]);
    final row = ReportExercises.read('الشنطة الرملية 3 في 12', matcher).exercises.single;
    expect((row.name, row.certainty), ('تمرين الشنطة الرملية', NameMatch.sure));
  });

  test('any mix of words and numbers is read without failing, and never beyond the app\'s limits', () {
    const words = [
      'بنش', 'بريس', 'سكوات', '3', '10', 'في', '60', 'كيلو', '،', '.', 'و', 'ب', 'مجموعات', 'عدة', 'دقيقة', 'ونص', //
      'المرة', 'الجاية', 'آخر', 'مجموعة', '-', 'x', '999999', '0', '2.5', 'راحة', 'كل', 'رجل', 'وعشرين', 'مع', 'معملناش', //
      'كلهم', 'وسكوات', 'تمرين', 'الباقي', 'زيها', 'نفس', 'الوزن', 'برضه', 'كده', 'ونفس', 'الكلام', 'نفسه', 'كان', //
      'العدات', 'المجموعات', 'والعدات', 'بس', 'بالظبط', 'اللي', 'فاتت', 'بتاعة',
    ];
    final random = Random(7);
    for (var i = 0; i < 3000; i++) {
      final text = [for (var n = random.nextInt(14); n >= 0; n--) words[random.nextInt(words.length)]].join(' ');
      for (final e in _read(text).exercises) {
        expect(e.sets.sets.length, lessThanOrEqualTo(ReportedSets.maxSets), reason: text);
        expect(e.sets.sets.every((s) => (s.reps ?? 1) >= 1 && (s.reps ?? 1) <= ReportedSets.maxReps), isTrue, reason: text);
      }
    }
  });
}
