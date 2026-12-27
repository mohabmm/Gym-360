import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/exercise_matcher.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_exercises.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_sets.dart';

import 'exercise_library_fixture.dart';

/// Numbers said out loud, as speech-to-text writes them down in words: what the coach finds in the
/// review has to be the weight and reps they said.
final _matcher = ExerciseMatcher(seededLibrary);

/// "10@25 10@25 10@25" for the only exercise in [text], with " (check)" when the coach is asked to look again.
String _sets(String text) {
  final read = ReportExercises.read(text, _matcher).exercises.single;
  return '${read.sets.sets.map(_set).join(' ')}${read.numbersNeedCheck ? ' (check)' : ''}';
}

String _set(ReportedSet s) {
  final done = s.seconds == null ? '${s.reps ?? '?'}' : '${s.seconds}s';
  return s.weight == null ? done : '$done@${s.weight.toString().replaceFirst('.0', '')}';
}

/// Every text is said about one exercise and must become exactly these sets.
void _said(String about, Map<String, String> texts) => group(about, () {
      texts.forEach((text, sets) => test(text, () => expect(_sets(text), sets)));
    });

/// What was left out of [text] and why, after its only exercise kept [sets].
void _leftOut(String text, String sets, String part, LeftOutReason reason) => test(text, () {
      expect(_sets(text), sets);
      expect(ReportExercises.read(text, _matcher).leftOut.map((l) => (l.text, l.reason)), [(part, reason)]);
    });

void _numbersInWords() {
  _said('numbers said in words', {
    'بنش بريس تلات مجموعات في عشرة بوزن خمسة وعشرين كيلو': '10@25 10@25 10@25',
    'سكوات مجموعتين في خمسة بوزن تسعة وتسعين كيلو': '5@99 5@99',
    'سكوات مجموعتين في تمانية بوزن مية وعشرين كيلو': '8@120 8@120',
    'سكوات مجموعتين في تمانية بوزن مية خمسة وعشرين كيلو': '8@125 8@125',
    'سكوات مجموعتين في خمسة بمية وخمسة وعشرين كيلو': '5@125 5@125',
    'سكوات مجموعتين في خمسة بمية وخمسة كيلو': '5@105 5@105',
    'سكوات مجموعتين في تمانية بوزن ميتين كيلو': '8@200 8@200',
    'ليج بريس تلتميت كيلو مجموعتين في 12': '12@300 12@300',
    'ليج بريس مجموعتين في عشرة بتلتميه وخمسين كيلو': '10@350 10@350',
    'بنش بريس مجموعتين في عشرة بوزن سبعة ونص كيلو': '10@7.5 10@7.5',
    'بنش بريس مجموعتين في عشرة ب 12 كيلو ونص': '10@12.5 10@12.5',
    'بنش بريس اتناشر وعشرة وتمانية': '12 10 8',
    'سكوات مجموعة واحدة خمس عدات بوزن مية كيلو': '5@100',
    'بنش بريس مجموعة واحدة في عشرة': '10',
  });
  _said('numbers written in digits', {
    'باي 3 في 12 بـ 12,5 كيلو': '12@12.5 12@12.5 12@12.5',
    'باي ٣ في ١٢ ب ١٢٫٥': '12@12.5 12@12.5 12@12.5',
    'باي 3 في 12,10,8': '12 10 8',
    'باي 3 في 12، 10، 8': '12 10 8',
    'بنش بريس 3x10@60': '10@60 10@60 10@60',
    'بنش بريس 3 مجموعات × 10 عدات × 60 كجم': '10@60 10@60 10@60',
    'bench press 3 sets of 10 reps at 60 kg': '10@60 10@60 10@60',
    'bench press 3 sets of 10 reps with 60 kilos': '10@60 10@60 10@60',
    'squats 2x5 100 kgs': '5@100 5@100',
    'لات بول داون 3 في 12 بـ 45 باوند': '12@20.5 12@20.5 12@20.5 (check)',
    'lat pulldown 2x12 100 lbs': '12@45.5 12@45.5 (check)',
  });
}

void _setsThatChange() {
  _said('each set keeps its own reps and kilos', {
    'بنش بريس 12 و10 و8 بوزن 40 و50 و60': '12@40 10@50 8@60',
    'سكوات 3 مجموعات 12 على 40 و10 على 50 و8 على 60': '12@40 10@50 8@60 (check)',
    'سكوات 3 مجموعات 12 على 40، 10 على 50، 8 على 60': '12@40 10@50 8@60 (check)',
    'سكوات 3 مجموعات، أول مجموعة 12 ب 40، تاني مجموعة 10 ب 50، تالت مجموعة 8 ب 60': '12@40 10@50 8@60 (check)',
    'سكوات أول سيت 10 ب 40 تاني سيت 8 ب 50 تالت سيت 6 ب 60': '10@40 8@50 6@60 (check)',
    'بنش بريس اتناشر باربعين وعشرة بخمسين وتمانية بستين': '12@40 10@50 8@60 (check)',
    'بنش بريس 10 عدات 40 كيلو 8 عدات 50 كيلو 6 عدات 60 كيلو': '10@40 8@50 6@60 (check)',
    'بنش بريس 3 مجموعات 40 كيلو 10 عدات 50 كيلو 8 عدات 60 كيلو 6 عدات': '10@40 8@50 6@60 (check)',
    'بنش بريس 40 في 10، 50 في 8، 60 في 6': '10@40 8@50 6@60 (check)',
    'بنش بريس مجموعة 12 ومجموعة 10 ومجموعة 8': '12 10 8 (check)',
    'بنش بريس مجموعة ب 40 12 عدة ومجموعة ب 50 10 عدات': '12@40 10@50 (check)',
    'سكوات 3 مجموعات أول مجموعة 12 وتاني مجموعة 10 وتالت مجموعة 8 ب 60 كيلو': '12@60 10@60 8@60',
    'سكوات 2 مجموعات 10 عدات ب 60 و 2 في 8 ب 70': '10@60 10@60 8@70 8@70 (check)',
  });
  _said('the same reps with a weight that changes', {
    'سكوات 3 في 10 ب 60، 70، 80': '10@60 10@70 10@80',
    'بنش بريس ب 40 وب 50 وب 60 في 10': '10@40 10@50 10@60 (check)',
    'بنش بريس 3 مجموعات 10 عدات ب 40 وب 50 وب 60': '10@40 10@50 10@60 (check)',
    'بنش بريس 3 مجموعات 10 عدات 60 65 70 كيلو': '10@60 10@65 10@70',
    'بنش بريس 3 مجموعات 30 40 50 كيلو في 10': '10@30 10@40 10@50',
    'بنش بريس 3 مجموعات 12 10 8 60 كيلو': '12@60 10@60 8@60',
    'سكوات 3 مجموعات بدأنا ب 40 كيلو وخلصنا ب 60 كيلو في 10 عدات': '10@40 10@60 10@60 (check)',
  });
  _said('the last set is different', {
    'بنش بريس 3 في 10 ب 60 وآخر مجموعة 6 عدات': '10@60 10@60 6@60 (check)',
    'بنش بريس 3 في 10 ب 60 وآخر مجموعة ب 70': '10@60 10@60 10@70 (check)',
    'بنش بريس 60 كيلو 3 مجموعات 10 عدات وآخر مجموعة 70 كيلو 6 عدات': '10@60 10@60 6@70 (check)',
    'بنش بريس آخر مجموعة 6 ب 80': '6@80 (check)',
    'بنش بريس آخر مجموعة ب 80': '?@80 (check)',
  });
}

void _whichIsWhich() {
  _said('sets and reps, whichever is said first: nobody does 12 sets of 3', {
    'سكوات 3 في 12': '12 12 12',
    'سكوات 12 في 3': '12 12 12 (check)',
    'سكوات 8 في 4': '8 8 8 8 (check)',
    'سكوات 6 في 5': '6 6 6 6 6 (check)',
    'سكوات 5 في 3': '3 3 3 3 3',
    'سكوات 5 في 5': '5 5 5 5 5',
    'سكوات 12 في 5': '12 12 12 12 12 (check)',
    'سكوات 11 في 6': '6@11 (check)',
    'بنش بريس 12 عدة 3 مجموعات': '12 12 12',
    'بنش بريس 12 عدة في 3': '12 12 12',
    'بنش بريس 3 مجموعات، 10': '10 10 10',
    'بنش بريس 3 مجموعات، كل مجموعة، 10': '10 10 10',
  });
  _said('which number is the kilos', {
    'بنش بريس 10 في 60 كيلو': '10@60 (check)',
    'بنش بريس 3 في 10 في 60': '10@60 10@60 10@60',
    'بنش بريس 3 في 10 في 60 كيلو': '10@60 10@60 10@60',
    'بنش بريس 3 في 10 كيلو 25': '10@25 10@25 10@25',
    'بنش بريس مية ومية وعشرة ومية وعشرين كيلو 3 مجموعات': '?@100 ?@110 ?@120',
  });
  _said('at most ten sets, as many as the app keeps', {
    'بوش اب 10 مجموعات 5 عدات': '5 5 5 5 5 5 5 5 5 5',
    'بوش اب 12 مجموعة 5 عدات': '5 5 5 5 5 5 5 5 5 5 (check)',
    'بوش اب 2.5 مجموعة 10 عدات': '10 10 (check)',
  });
}

void _rangesAndTimes() {
  _said('"from 8 to 12" keeps the lower number for every set', {
    'بنش بريس 3 في 8-12 ب 60': '8@60 8@60 8@60 (check)',
    'بنش بريس 3 مجموعات من 8 ل 12 عدة ب 60': '8@60 8@60 8@60 (check)',
    'سكوات 3 في 10 لاتناشر ب 80': '10@80 10@80 10@80 (check)',
    'سكوات من 10 لحد 12 عدة 3 مجموعات': '10 10 10 (check)',
  });
  _said('times', {
    'بلانك مرة واحدة دقيقة': '60s',
    'بلانك دقيقتين ونص': '150s',
    'بلانك دقيقة وربع': '75s',
    'بلانك دقيقة وعشرين ثانية': '80s',
    'بلانك دقيقة و 20 ثانية': '80s',
    'بلانك مجموعتين دقيقة وعشرة ثواني': '70s 70s',
    'بلانك 45 ثانية في 3': '45s 45s 45s',
    'مشاية سرعة 6 لمدة 10 دقايق': '600s',
    'مشاية 10 دقايق على سرعة 6 وانحدار 5': '600s (check)',
    'عجلة ربع ساعة': '900s',
    'عجلة 16 دقيقة': '960s',
    'سكوات 2 في دقيقة وبعدين 10 عدات': '60s 60s 10 (check)',
  });
}

void _besideTheSets() {
  _said('what is said beside the sets is no exercise and no weight', {
    'بنش بريس 3 في 10 وراحة دقيقتين بين كل مجموعة': '10 10 10 (check)',
    'بنش بريس 2 في 12 على 50 راحة بين المجموعات دقيقة': '12@50 12@50 (check)',
    'عقلة 3 في 8 بوزن الجسم': '8 8 8',
    'بنش بريس 2 في 10 راحة 90': '10 10 (check)',
    'بلانك مجموعتين 30 ثانية راحة 45 ثانية': '30s 30s (check)',
    'عملنا 4 تمارين: بنش بريس 2 في 10': '10 10',
    'رو دمبل دراع واحدة 2 في 10': '10 10',
    'لات بول داون 3 في 12 على 8 بلاطات': '12 12 12 (check)',
    'دمبل بريس 3 في 10 ب 20 كيلو كل ايد': '10@20 10@20 10@20 (check)',
    'بنش بريس 3 مجموعات 10 عدات كل دمبل 20 كيلو': '10@20 10@20 10@20 (check)',
  });
  _said('the weight in a sentence of its own', {
    'بنش بريس 3 في 10 والوزن كان 60 كيلو': '10@60 10@60 10@60 (check)',
    'بنش بريس 3 في 10. الوزن 60': '10@60 10@60 10@60 (check)',
  });
  _said('the app never keeps a number that cannot be right', {
    'سكوات 3 في 10 ب 600': '10 10 10 (check)',
    'سكوات 2 في 10.5 ب 60': '?@60 ?@60 (check)',
  });
  group('another weight whose sets were not said is shown to the coach, not made into an exercise', () {
    _leftOut('سكوات 2 في 10 ب 60 وصلنا ل 70', '10@60 10@60', 'وصلنا ل 70', LeftOutReason.notDone);
    _leftOut('سكوات 2 في 10 ب 60 زودناها ل 70', '10@60 10@60', 'زودناها ل 70', LeftOutReason.notDone);
    _leftOut('سكوات 2 في 10 ب 60 نزلنا لخمسين', '10@60 10@60', 'نزلنا لخمسين', LeftOutReason.notDone);
    _leftOut('سكوات 2 في 10 ب 60 والجاي 65', '10@60 10@60', 'والجاي 65', LeftOutReason.nextSession);
  });
  _said('with no other numbers, the weight reached is the weight', {'سكوات وصلنا لمية كيلو 2 في 5': '5@100 5@100'});
}

void _repsThenWeights() {
  _said('the reps once, then a weight for each set, with no "ب" between', {
    'بنش بريس 3 في 10 40 45 50 كيلو': '10@40 10@45 10@50',
    'بنش بريس 3 في 10 40 و45 و50 كيلو': '10@40 10@45 10@50',
    'بنش بريس 3 في 10، 40 45 50 كيلو': '10@40 10@45 10@50',
    'بنش بريس 3 مجموعات 10 40 45 50 كيلو': '10@40 10@45 10@50',
    'بنش بريس 3 في 10 40 30 20 كيلو': '10@40 10@30 10@20',
    'بنش بريس 3 في 12 10 8 40 50 60 كيلو': '12@40 10@50 8@60',
    'باي 3 في 12 5 7.5 10 كيلو': '12@5 12@7.5 12@10',
    'بنش بريس 4 في 10 40 45 50 كيلو': '10@40 10@45 10@50 10@50 (check)',
    'بنش بريس 10 40 45 50 كيلو': '10@40 10@45 10@50 (check)',
    'بنش بريس 10 عدات ب 40 و45 و50': '10@40 10@45 10@50 (check)',
  });
  _said('one weight after the reps is the weight of them all', {
    'بنش بريس 3 في 12 10 8 60 كيلو': '12@60 10@60 8@60',
    'بنش بريس 3 في 10 12 14 60 كيلو': '10@60 12@60 14@60',
    'باي 3 في 12 10 8 9 كيلو': '12@9 10@9 8@9',
    'باي 2 في 12 10 12 كيلو': '12@12 10@12',
    'سكوات 2 في 30 40 كيلو': '30@40 30@40',
    'سكوات 3 في 30 25 25 60 كيلو': '30@60 25@60 25@60',
  });
  _said('the last set\'s own weight stays on the last set', {
    'بنش بريس 3 في 10 ب 60 وآخر مجموعة 8 ب 70': '10@60 10@60 8@70 (check)',
  });
  _said('a weight that was said is never replaced by the number before "في"', {
    'سكوات 12 في 5 ب 60': '12@60 12@60 12@60 12@60 12@60 (check)',
    'سكوات 40 في 10': '10@40 (check)',
    'سكوات 12 في 10 ب 60': '${List.filled(10, '12@60').join(' ')} (check)',
    'سكوات 12 في 10 60 كيلو': '${List.filled(10, '12@60').join(' ')} (check)',
  });
}

void _whoseNumbers() => group('the next exercise keeps its own numbers', () {
      const read = {
        'سكوات 3 مجموعات 10 عدات ب 60 وبوش اب 12 عدة': ['10@60 10@60 10@60', '12'],
        'بنش بريس 4 مجموعات 12 ب 40، 10 ب 50. سكوات 2 في 10': ['12@40 10@50 10@50 10@50', '10 10'],
        'بنش بريس 3 في 10 50 60 70 كيلو سكوات 2 في 8': ['10@50 10@60 10@70', '8 8'],
        'بنش بريس 12 في مرتين 40 كيلو سكوات 2 في 8': ['12@40 12@40', '8 8'],
        'بنش بريس 12 في 3 مجموعات ب 40 سكوات 2 في 8': ['12@40 12@40 12@40', '8 8'],
        'بنش بريس 12 عدة مرتين 40 كيلو سكوات 2 في 8': ['12@40 12@40', '8 8'],
        'بنش بريس 3 في 10 في 60 كيلو سكوات 2 في 12': ['10@60 10@60 10@60', '12 12'],
        'بنش بريس 3 مجموعات 8 لحد 12 ب 40 سكوات 2 في 8': ['8@40 8@40 8@40', '8 8'],
        'بنش بريس 2 في 10 ب 60 راحة بين كل مجموعة دقيقتين سكوات 2 في 8': ['10@60 10@60', '8 8'],
        'بنش بريس 2 مجموعات 12 عدة ب 40، تفتيح 2 في 15': ['12@40 12@40', '15 15'],
        'بنش بريس 2 مجموعة 12 ب 40 و10 ب 50 وتفتيح 2 في 12 ب 10': ['12@40 10@50', '12@10 12@10'],
      };
      read.forEach((text, sets) => test(text, () {
            final exercises = ReportExercises.read(text, _matcher).exercises;
            expect(exercises.map((e) => e.sets.sets.map(_set).join(' ')), sets);
          }));

      test("the trainee's own weight is not put on the first exercise", () {
        final read = ReportExercises.read('النهارده الوزن 82 كيلو وعملنا سكوات 2 في 10', _matcher);
        expect(read.exercises.last.name, 'Barbell Back Squat');
        expect(read.exercises.last.sets.sets.map(_set), ['10', '10']);
      });
    });

void main() {
  _numbersInWords();
  _setsThatChange();
  _whichIsWhich();
  _rangesAndTimes();
  _besideTheSets();
  _repsThenWeights();
  _whoseNumbers();
}
