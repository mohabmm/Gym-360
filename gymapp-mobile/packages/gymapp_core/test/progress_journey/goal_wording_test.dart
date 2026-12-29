import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  group('target weight', () {
    test('only a believable body weight counts', () {
      expect(TargetWeightInput.isRealistic(82), isTrue);
      expect(TargetWeightInput.isRealistic(30), isTrue);
      expect(TargetWeightInput.isRealistic(250), isTrue);
      // "2" is "lose 2 kg" typed in the wrong box; it used to become "lose 81.6 kg".
      expect(TargetWeightInput.isRealistic(2), isFalse);
      expect(TargetWeightInput.isRealistic(400), isFalse);
      expect(TargetWeightInput.isRealistic(null), isFalse);
    });

    test('empty means no target; a typed value must be in range', () {
      expect(TargetWeightInput.parse('').isValid, isTrue);
      expect(TargetWeightInput.parse('78,5').isValid, isTrue);
      expect(TargetWeightInput.parse('٧٨٫٥').kg, 78.5, reason: 'typed on an Arabic keyboard');
      expect(TargetWeightInput.parse('2').isValid, isFalse);
      expect(TargetWeightInput.parse('abc').isValid, isFalse);
    });
  });

  group('Arabic weeks', () {
    test('singular, dual, 3–10 plural, then singular again', () {
      expect(GoalRoadmapStrings.weeksAr(1), 'أسبوع');
      expect(GoalRoadmapStrings.weeksAr(2), 'أسبوعين');
      expect(GoalRoadmapStrings.weeksAr(9), '9 أسابيع');
      expect(GoalRoadmapStrings.weeksAr(10), '10 أسابيع');
      expect(GoalRoadmapStrings.weeksAr(14), '14 أسبوع');
    });

    test('the countdown and the estimate use them', () {
      const s = GoalRoadmapStrings(true);
      final roadmap = GoalRoadmap(
        eventType: GoalEventType.summer,
        eventDate: DateTime(2027, 2, 17),
        weeksLeft: 9,
        phases: GoalRoadmap.phasesFor(9),
        expected: const ExpectedResult(minKg: 4.5, maxKg: 9, isGain: false, fromCoach: false),
      );
      expect(s.countdown(roadmap), endsWith('فاضل 9 أسابيع'));
      expect(
        s.expected(roadmap, const Estimator(null)),
        'تقدير تلقائي بمعدل آمن: نزول 4.5 – 9 كجم في 9 أسابيع',
      );
    });
  });
}
