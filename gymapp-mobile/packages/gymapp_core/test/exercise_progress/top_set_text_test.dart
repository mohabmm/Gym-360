import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  const ar = ExerciseProgressStrings(true);
  const en = ExerciseProgressStrings(false);

  test('reps × weight stays in that order on an Arabic screen', () {
    // Left-to-right isolate marks: without them the two numbers swap around the "×".
    expect(ar.topSetValue(const ExerciseSetEntryModel(reps: 10, weight: 85)), '\u206610×85\u2069');
    expect(en.topSetValue(const ExerciseSetEntryModel(reps: 10, weight: 85)), '10×85');
  });

  test('a line that stands on its own says the kilos', () {
    expect(ar.topSetWithUnit(const ExerciseSetEntryModel(reps: 10, weight: 85)), '\u206610×85\u2069 كجم');
    expect(en.topSetWithUnit(const ExerciseSetEntryModel(reps: 10, weight: 62.5)), '10×62.5 kg');
    expect(ar.topSetWithUnit(const ExerciseSetEntryModel(reps: null, weight: 85)), '85 كجم');
  });

  test('a week of sessions names its month once, and both months when it crosses into the next', () {
    String week(ExerciseProgressStrings s, DateTime from) => s.weekRange(from, DateTime(from.year, from.month, from.day + 6));

    expect([week(ar, DateTime(2026, 11, 7)), week(en, DateTime(2026, 11, 7))], ['7 – 13 نوفمبر', 'Nov 7 – 13']);
    expect([week(ar, DateTime(2026, 12, 26)), week(en, DateTime(2026, 12, 26))], ['26 ديسمبر – 1 يناير', 'Dec 26 – Jan 1']);
  });

  test('this month against the last: more, fewer or the same number of sessions', () {
    String against(int now, int before) =>
        ar.sessionsVs(MonthlyRecap(month: const ProgressMonth(2027, 1), sessions: now, previousSessions: before));

    expect([against(9, 6), against(5, 6), against(6, 6)], ['▲ 3 عن ديسمبر', '▼ 1 عن ديسمبر', 'نفس ديسمبر']);
  });
}
