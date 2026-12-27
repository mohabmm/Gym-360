import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/exercise_matcher.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_exercises.dart';

import 'exercise_library_fixture.dart';

/// Numbers said out loud, as speech-to-text writes them down in words: what the coach finds in the
/// review has to be the weight and reps they said.
final _matcher = ExerciseMatcher(seededLibrary);

/// "10@25 10@25 10@25" for the only exercise in [text].
String _sets(String text) {
  final exercise = ReportExercises.read(text, _matcher).exercises.single;
  String plain(double? v) => v == null ? '?' : (v == v.roundToDouble() ? '${v.round()}' : '$v');
  return [
    for (final s in exercise.sets.sets)
      '${s.seconds != null ? '${s.seconds}s' : s.reps ?? '?'}${s.weight == null ? '' : '@${plain(s.weight)}'}'
  ].join(' ');
}

void main() {
  const said = {
    'a unit and tens is one number': ('بنش بريس تلات مجموعات في عشرة بوزن خمسة وعشرين كيلو', '10@25 10@25 10@25'),
    'nine and ninety': ('سكوات مجموعتين في خمسة بوزن تسعة وتسعين كيلو', '5@99 5@99'),
    'a hundred and tens': ('سكوات مجموعتين في تمانية بوزن مية وعشرين كيلو', '8@120 8@120'),
    'a hundred, a unit and tens': ('سكوات مجموعتين في تمانية بوزن مية خمسة وعشرين كيلو', '8@125 8@125'),
    'two hundred': ('سكوات مجموعتين في تمانية بوزن ميتين كيلو', '8@200 8@200'),
    'a half kilo': ('بنش بريس مجموعتين في عشرة بوزن سبعة ونص كيلو', '10@7.5 10@7.5'),
    'reps that change from set to set stay apart': ('بنش بريس اتناشر وعشرة وتمانية', '12 10 8'),
    'reps and kilos that change together': ('بنش بريس 12 و10 و8 بوزن 40 و50 و60', '12@40 10@50 8@60'),
    'one set, said in words': ('سكوات مجموعة واحدة خمس عدات بوزن مية كيلو', '5@100'),
    'one set in ten': ('بنش بريس مجموعة واحدة في عشرة', '10'),
    'once, for a minute': ('بلانك مرة واحدة دقيقة', '60s'),
  };
  for (final MapEntry(key: what, value: (text, sets)) in said.entries) {
    test('$what: $text', () => expect(_sets(text), sets));
  }
}
