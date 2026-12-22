import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  const ar = ExerciseProgressStrings(true);
  const en = ExerciseProgressStrings(false);

  test('weight × reps stays in that order on an Arabic screen', () {
    // Left-to-right isolate marks: without them the two numbers swap around the "×".
    expect(ar.topSetValue(85, 10), '\u206685 × 10\u2069');
    expect(en.topSetValue(85, 10), '85 × 10');
  });

  test('a line that stands on its own says what the first number is', () {
    expect(ar.topSetWithUnit(85, 10), '85 كجم × 10');
    expect(en.topSetWithUnit(62.5, 10), '62.5 kg × 10');
    expect(ar.topSetWithUnit(85, null), '85 كجم');
  });
}
