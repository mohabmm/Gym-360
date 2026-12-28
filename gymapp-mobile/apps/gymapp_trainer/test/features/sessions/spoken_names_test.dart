import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/arabic_words.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/exercise_matcher.dart';

import 'exercise_library_fixture.dart';

/// Which exercise the coach's words mean: a wrong one puts the sets in the wrong history.
final _matcher = ExerciseMatcher(seededLibrary);

PhraseMatch _match(String said) => _matcher.match([
      for (final m in RegExp(r'[\p{L}\p{M}\p{N}]+', unicode: true).allMatches(said)) ArabicWords.normalize(m[0]!),
    ]);

void _means(String about, Map<String, String> names) => group(about, () {
      names.forEach((said, name) => test(said, () => expect(_match(said).exercise?.name, name)));
    });

/// Names the reader cannot tell apart from a more usual exercise: the coach picks from the others.
const _notTold = {
  'تمرين الضغط بوضع القمة', 'رفع السمانة بوضع الانحناء', 'V-Ups', 'تمرين V للبطن', 'رفع الركبتين عالياً', //
};

String? _wrongName(String name, String wanted) {
  final found = _match(name).exercise?.name;
  return found == wanted ? null : '$name was read as $found';
}

void _shortNames() {
  _means('a short name is the usual exercise of that name', {
    'بنش': 'Barbell Bench Press',
    'بنش عالي': 'Incline Barbell Bench Press',
    'بنش مايل دمبل': 'Incline Dumbbell Bench Press',
    'سكوات': 'Barbell Back Squat',
    'باي': 'Dumbbell Curl',
    'باي بار': 'Barbell Curl',
    'تراي حبل': 'Tricep Rope Pushdown',
    'سمانة': 'Standing Calf Raise (Machine)',
    'سمانة واقف': 'Standing Calf Raise (Machine)',
    'سمانة قاعد': 'Seated Calf Raise (Machine)',
    'سحب عالي': 'Lat Pulldown',
    'سحب ارضي': 'Seated Cable Row',
    'رفرفة': 'Dumbbell Lateral Raise',
    'رفرفة امامي': 'Dumbbell Front Raise',
    'تفتيح عالي دمبل': 'Incline Dumbbell Fly',
    'رفع رجل معلق': 'Hanging Leg Raises',
    'عقلة': 'Pull-Ups',
    'RDL': 'Romanian Deadlift',
    'pushups': 'Push-Ups',
  });
  _means('with "the", "and" or "with" stuck to it, or a remark around it', {
    'والسكوات': 'Barbell Back Squat',
    'بالليج بريس': 'Leg Press',
    'عالبنش بريس': 'Barbell Bench Press',
    'اللات البول داون': 'Lat Pulldown',
    'النهارده تمرين السكوات كان كويس': 'Barbell Back Squat',
  });
  _means('as speech to text misspells it', {
    'سكواتت': 'Barbell Back Squat',
    'ديدلفيت': 'Conventional Deadlift',
    'اكستنشين رجل': 'Leg Extension Machine',
    'ترايسبيس': 'Tricep Rope Pushdown',
    'رومانيين ديدليفت': 'Romanian Deadlift',
  });
}

/// What coaches call them in the gym; each used to be another exercise, or none.
void _gymNames() {
  const names = {
    'سحب امامي': 'Lat Pulldown',
    'كتف جانبي': 'Dumbbell Lateral Raise',
    'فرنش بريس': 'Skull Crusher (EZ-Bar)',
    'تراي اوفرهيد': 'Dumbbell Overhead Tricep Extension',
    'ماونتن كلايمر': 'Mountain Climbers',
    'جود مورنينج': 'Good Morning',
  };
  names.forEach((said, name) => test(said, () => expect(_match(said).exercise?.name, name)));
}

void main() {
  _gymNames();
  _shortNames();

  test("every exercise of the gym's library is found by its own English and Arabic name", () {
    final wrong = [
      for (final exercise in seededLibrary)
        for (final name in [exercise.name, exercise.nameAr!].where((n) => !_notTold.contains(n)))
          _wrongName(name, exercise.name),
    ];
    expect(wrong.nonNulls, isEmpty);
  });

  test('a name said whole is sure; a misspelt or half understood one asks the coach to look', () {
    NameMatch certainty(String said) => _match(said).certainty;
    expect(certainty('ليج بريس'), NameMatch.sure);
    expect(certainty('سكواتت'), NameMatch.likely);
    expect(certainty('ليج بريس بتاع الزحليقة'), isNot(NameMatch.sure));
  });

  test('words that only look a little like an exercise are not turned into one', () {
    for (final word in ['ركبته', 'تعبان', 'مبسوط', 'سكر', 'الاسبوع', 'كباري']) {
      expect(_match(word).exercise, isNull, reason: word);
    }
  });

  test('"انكلاين" is the press, not the curl or the walk that also have the word', () {
    const names = {
      'انكلاين': 'Incline Barbell Bench Press',
      'انكلاين دمبل': 'Incline Dumbbell Bench Press',
      'ديكلاين دمبل': 'Decline Dumbbell Bench Press',
      'باي انكلاين': 'Incline Dumbbell Curl',
    };
    expect({for (final said in names.keys) said: _match(said).exercise?.name}, names);
  });

  test('a remark with a word of an exercise in it names none', () {
    for (final remark in ['نبضه عالي', 'نفسه عالي', 'الجهاز عطلان']) {
      expect(_match(remark).exercise, isNull, reason: remark);
    }
  });

  test('a muscle alone is no exercise: "chest" can be ten of them', () {
    final chest = _match('صدر');
    expect((chest.exercise, chest.isOnlyMuscle), (null, true));
  });

  test('the others the coach can pick from are close ones, and not the one already chosen', () {
    final press = _match('بنش بريس');
    expect(press.alternatives.map((e) => e.name), isNot(contains(press.exercise!.name)));
    expect(press.alternatives, hasLength(3));
    expect(press.alternatives.map((e) => e.name), everyElement(contains('Bench Press')));
  });

  test("a gym's exercise with no Arabic name, or an empty one, is found by its English name", () {
    const own = [LibraryName(name: 'Sled Drag'), LibraryName(name: 'Tire Flip', nameAr: ' ')];
    final matcher = ExerciseMatcher(own);
    expect(matcher.match(['sled', 'drag']).exercise, own.first);
    expect(matcher.match(['tire', 'flip']).exercise, own.last);
    expect(own.map((e) => e.display(true)), ['Sled Drag', 'Tire Flip']);
    expect(const LibraryName(name: 'Plank', nameAr: 'البلانك').display(true), 'البلانك');
    expect(const LibraryName(name: 'Plank', nameAr: 'البلانك').display(false), 'Plank');
  });
}
