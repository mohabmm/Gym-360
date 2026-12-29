import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_draft.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/report_exercises/report_review_strings.dart';

/// "3 مجموعات × 12 عدات" read wrong: from 11 on the word is «عدة», from 3 to 10 it is «عدات».
void main() {
  ExerciseRowDraft row(List<String> reps) =>
      ExerciseRowDraft(name: 'سكوات', sets: [for (final r in reps) SetDraft(reps: r)]);

  for (final (reps, line) in [
    (['12', '12', '12'], '3 مجموعات × 12 عدة'),
    (['10', '10', '10'], '3 مجموعات × 10 عدات'),
    (['12', '10', '8'], '12، 10، 8 عدات'),
    (['8', '10', '15'], '8، 10، 15 عدة'),
  ]) {
    test('${reps.join('-')} reads "$line"', () {
      expect(const ReportReviewStrings(true).summary(row(reps)), line);
    });
  }

  test('English keeps its own word', () {
    expect(const ReportReviewStrings(false).summary(row(['12', '12'])), '2 sets × 12 reps');
  });
}
