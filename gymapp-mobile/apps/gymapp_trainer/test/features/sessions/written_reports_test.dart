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
    'سكوات بطارتين 3 في 10': ['10 10 10 (check)'],
    'ليج بريس طارة 20 كل ناحية 3 في 12 وسكوات 2 في 10': ['12 12 12 (check)', '10 10'],
    'تراي كيبل الطوبة رقم 7 3 في 12': ['12 12 12 (check)'],
  });
  _reads('a record keeps its kilos', {
    'ديدليفت كسر رقم 120 كيلو في 3': ['3@120 (check)'],
    'بنش بريس حقق رقم 100 كيلو': ['?@100 (check)'],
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
  _reads('reps that go up set by set', {
    'عقلة 2 3 4': ['2 3 4'],
    'عقلة 3 4 5 5': ['3 4 5 5'],
    'ديدليفت 2 3 5 ب 100': ['2@100 3@100 5@100'],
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
    'سكوات 60 كيلو 10 10 8': ['10@60 10@60 8@60'],
    'سكوات 60 كيلو 8-10 عدات': ['8@60 (check)'],
    'سكوات 2 في 10 ب 30 و20': ['10@30 10@20'],
    'سكوات ب 60 عشرة وعشرة وتمانية وليج بريس 2 في 12': ['10@60 10@60 8@60', '12 12'],
  });
}

void _saidAnotherWay() {
  _reads('tens and eights', {
    'بنش بريس تلات عشرات ب 60': ['10@60 10@60 10@60'],
    'سكوات 4 تمانيات': ['8 8 8 8'],
    'سكوات اربع مجاميع عشرات': ['10 10 10 10'],
  });
  _reads('"ب" said about the reps is not kilos', {
    'بنش بريس 2 مجموعات ب 10 عدات ب 60 كيلو': ['10@60 10@60'],
    'بنش بريس مجموعتين بعشر عدات': ['10 10'],
    'بنش بريس ب 10 عدات 2 مجموعات': ['10 10'],
    'بنش بريس 2 مجموعات ب 10': ['?@10 ?@10'],
    'بنش بريس ب 40 عدات 12 وب 50 عدات 10': ['12@40 10@50 (check)'],
  });
  _reads('reps and kilos in turn, with no word between them', {
    'بنش بريس عشرة ستين تمانية سبعين ستة تمانين': ['10@60 8@70 6@80 (check)'],
    'بنش بريس عشرة ستين كيلو تمانية سبعين كيلو': ['10@60 8@70 (check)'],
    'بنش بريس 60 10 70 8': ['10@60 8@70 (check)'],
    'كرانشز 30 25 40 30': ['30 25 40 30'],
  });
  _reads('the weights and the reps as two lists', {
    'بنش بريس الأوزان 40 50 60 والعدات 12 10 8': ['12@40 10@50 8@60'],
    'بنش بريس 3 مجموعات 12 10 8 والأوزان 40 50 60': ['12@40 10@50 8@60'],
    'بنش بريس بدأ ب 40 وخلص ب 60 2 في 10': ['10@40 10@60 (check)'],
  });
  _reads('numbers as speech to text writes them', {
    'سكوات 2 في 5 ب ميت كيلو': ['5@100 5@100'],
    'سكوات 2 في 5 ب خمسة وتمنين': ['5@85 5@85'],
    'سكوات 2 في 5 ب خمسة و خمسين كيلو': ['5@55 5@55'],
    'سكوات 2 في 5 ب مية و عشرين': ['5@120 5@120'],
    'سكوات بوزن 60 كيلو جرام 2 في 10': ['10@60 10@60'],
    'سكوات 60 كيلوجرامات 2 في 10': ['10@60 10@60'],
  });
  _reads('"the same" said before the name of the next exercise', {
    'سكوات 2 في 10 ونفس الكلام ليج كيرل': ['10 10', '10 10 (check)'],
    'سكوات 2 في 10. نفس الكلام ليج كيرل': ['10 10', '10 10 (check)'],
    'سكوات 2 في 10 ب 60 وليج بريس 2 في 12 ب 100 وليج كيرل زيها': ['10@60 10@60', '12@100 12@100', '12@100 12@100 (check)'],
  });
  _reads('"but the last set"', {
    'بنش بريس 3 في 10 لكن آخر مجموعة عمل 8 بس': ['10 10 8 (check)'],
    'بنش بريس 3 في 10 ب 60 ما عدا آخر مجموعة 8': ['10@60 10@60 8@60 (check)'],
  });
}

/// Speech to text often writes what the coach said in formal Arabic.
void _formalArabic() {
  _reads('numbers in formal Arabic', {
    'بنش بريس مجموعتين في اثنا عشر عدة بوزن أربعين كيلوغرام': ['12@40 12@40'],
    'بنش بريس مجموعتين خمسة عشر عدة بثلاثين': ['15@30 15@30'],
    'بنش بريس مجموعتين في خمس عشرة عدة': ['15 15'],
    'سكوات مجموعتين في أحد عشر': ['11 11'],
    'سكوات مجموعتين في ثمانية بستة عشر كيلو': ['8@16 8@16'],
    'سكوات مجموعتين في ثمانية بوزن مئة وعشرين': ['8@120 8@120'],
    'سكوات مجموعتين في عشرة بوزن مائتين وعشرين كيلو': ['10@220 10@220'],
    'ليج بريس مجموعتين في 10 بوزن ثلاثمائة كيلو': ['10@300 10@300'],
    'بنش بريس مجموعتين 10 تكرارات بوزن أربعون كيلو': ['10@40 10@40'],
    'بنش بريس مجموعتين لكل مجموعة 12 تكراراً بوزن 40 كيلو جراماً': ['12@40 12@40'],
    'بلانك مجموعتين لمدة ثلاثون ثانية': ['30s 30s'],
  });
  _reads('three sets of ten are not thirteen', {
    'سكوات تلاتة عشر عدات': ['10 10 10 (check)'],
    'سكوات تلاتة عشرة': ['10 10 10 (check)'],
  });
  _reads('each set by its name', {
    'بنش بريس المجموعة الأولى 12 عدة ب 40 المجموعة الثانية 10 عدات ب 50': ['12@40 10@50 (check)'],
    'بنش بريس الأولى 12 ب 40 والثانية 10 ب 50 والثالثة 8 ب 60': ['12@40 10@50 8@60 (check)'],
    'سكوات اربع جولات، كل جولة عشر عدات، بوزن خمسين كيلو': ['10@50 10@50 10@50 10@50'],
    'سكوات 2 في 10 ب 60 ومجموعة تالتة 8 ب 65': ['10@60 10@60 8@65 (check)'],
  });
  _reads('what the member weighs, and the number of a pin, are not lifted', {
    'سكوات 2 في 10 وزن جسمه 80': ['10 10 (check)'],
    'سكوات 2 في 10 وزن جسمه 80 كيلو وبعدين ليج بريس 2 في 12 ب 100': ['10 10 (check)', '12@100 12@100'],
    'تراي كيبل 2 في 12 طوبة 6': ['12 12 (check)'],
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
    'بلانك 3 سيت 1:30': ['90s 90s 90s'],
    'بلانك 3 سيت 1:00 دقيقة': ['60s 60s 60s'],
    'الساعة 7:30 بدأنا سكوات 2 في 10': ['10 10'],
    'الساعة 7 ونص بدأنا سكوات 2 في 10': ['10 10'],
  });
  _reads('how steep the treadmill was is not an incline press', {
    'مشاية 10 دقايق على انكلاين 10': ['600s (check)'],
    'اشتغلنا على انكلاين 3 في 10 ب 40': ['10@40 10@40 10@40'],
    'اشتغلنا على انكلاين 12 10 8': ['12 10 8'],
  });
}

void _whatTheCoachSees() => group('what the coach is shown', () {
      test('a bar or a dumbbell alone is no exercise: it is in a dozen of them', () {
        for (final said in ['دمبل', 'كيبل', 'سميث', 'بالبار']) {
          final exercise = _read('$said 3 في 10 ب 12').exercises.single;
          expect((exercise.library, exercise.name), (null, said), reason: said);
        }
      });

      test('"عالي" alone may be a pull or a press: the coach says which', () {
        final said = _read('سحب ارضي 3 في 12 ب 50 وعالي 3 في 12 ب 50').exercises;
        expect([for (final e in said) e.library?.name], ['Seated Cable Row', null]);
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
  _saidAnotherWay();
  _formalArabic();
  _typed();
  _whatTheCoachSees();
}
