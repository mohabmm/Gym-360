import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_core/src/progress_journey/widgets/goal_roadmap_fields.dart';

void main() {
  group('phases', () {
    test('week 1 is the trial, the rest splits 25/45/30 and covers every week', () {
      final phases = GoalRoadmap.phasesFor(13);
      expect(phases.map((p) => p.phase), RoadmapPhase.values);
      expect(phases.first.startWeek, 1);
      expect(phases.first.endWeek, 1);
      expect(phases.map((p) => p.weeks).toList(), [1, 3, 5, 4]);
      expect(phases.last.endWeek, 13);
    });

    test('a very short run has only the trial and a final stretch', () {
      expect(GoalRoadmap.phasesFor(1).map((p) => p.phase), [RoadmapPhase.trial]);
      final three = GoalRoadmap.phasesFor(3);
      expect(three.map((p) => p.phase), [RoadmapPhase.trial, RoadmapPhase.finish]);
      expect(three.last.endWeek, 3);
    });
  });

  test('from four weeks on, every stage gets at least a week', () {
    expect(GoalRoadmap.phasesFor(4).map((p) => (p.phase, p.startWeek, p.endWeek)), [
      (RoadmapPhase.trial, 1, 1),
      (RoadmapPhase.foundation, 2, 2),
      (RoadmapPhase.main, 3, 3),
      (RoadmapPhase.finish, 4, 4),
    ]);
    for (var weeks = 4; weeks <= 52; weeks++) {
      final phases = GoalRoadmap.phasesFor(weeks);
      expect((phases.length, phases.last.endWeek), (4, weeks));
    }
  });

  test('weeks until the event round up and never go below 1', () {
    final now = DateTime(2026, 12, 9, 22);
    expect(GoalRoadmap.weeksUntil(DateTime(2026, 12, 23), now), 2);
    expect(GoalRoadmap.weeksUntil(DateTime(2026, 12, 24), now), 3);
    expect(GoalRoadmap.weeksUntil(DateTime(2026, 12, 10), now), 1);
  });

  group('expected result', () {
    ProgressGoalModel goal(ProgressGoalType type, {double? target, double? min, double? max}) =>
        ProgressGoalModel(goal: type, targetWeight: target, expectedMinKg: min, expectedMaxKg: max);

    test("the coach's range wins", () {
      final r = GoalRoadmap.expectedFor(goal(ProgressGoalType.loseFat, min: 7, max: 11), 90, 14)!;
      expect((r.minKg, r.maxKg, r.fromCoach), (7.0, 11.0, true));
    });

    test('fat loss falls back to 0.5–1 kg a week', () {
      final r = GoalRoadmap.expectedFor(goal(ProgressGoalType.loseFat), 90, 12)!;
      expect((r.minKg, r.maxKg, r.fromCoach, r.isGain), (6.0, 12.0, false, false));
    });

    test('the estimate never passes the target weight', () {
      final r = GoalRoadmap.expectedFor(goal(ProgressGoalType.loseFat, target: 82), 90, 20)!;
      expect((r.minKg, r.maxKg), (8.0, 8.0));
      expect(GoalRoadmap.expectedFor(goal(ProgressGoalType.loseFat, target: 92), 90, 20), isNull);
    });

    test('a member already at the target, or with less than half a kilo to go, is promised nothing', () {
      ExpectedResult? at(double kg) =>
          GoalRoadmap.expectedFor(const ProgressGoalModel(goal: ProgressGoalType.loseFat, targetWeight: 80), kg, 8);
      expect([79.0, 80.0, 80.4].map(at), [null, null, null]);
      expect((at(80.5)!.minKg, at(80.5)!.maxKg), (0.5, 0.5));
    });

    test('muscle gain is slow and rounds down to half kilos', () {
      final r = GoalRoadmap.expectedFor(goal(ProgressGoalType.buildMuscle), 70, 10)!;
      expect((r.minKg, r.maxKg, r.isGain), (1.0, 2.5, true));
    });

    test('general fitness has no number', () {
      expect(GoalRoadmap.expectedFor(goal(ProgressGoalType.generalFitness), 80, 10), isNull);
    });
  });

  test('the goal JSON carries the date and range', () {
    final g = ProgressGoalModel.tryFromJson({
      'goal': 'LoseFat',
      'eventType': 'Wedding',
      'eventDate': '2027-03-15',
      'eventLabel': 'فرح أختي',
      'expectedMinKg': 7,
      'expectedMaxKg': 11,
    })!;
    expect(g.eventType, GoalEventType.wedding);
    expect(g.eventDate, DateTime(2027, 3, 15));
    expect(g.hasEvent && g.hasCoachRange, isTrue);
  });

  test('the goal request sends the roadmap only when the picker showed it', () {
    expect(const GoalSelection(ProgressGoalType.loseFat, 80).toJson().containsKey('roadmap'), isFalse);
    final json = GoalSelection(
      ProgressGoalType.loseFat,
      null,
      roadmap: GoalRoadmapSelection(eventType: GoalEventType.summer, eventDate: DateTime(2027, 6, 1)),
    ).toJson();
    expect(json['roadmap'], containsPair('eventDate', '2027-06-01'));
    expect(json['roadmap'], containsPair('eventType', 'Summer'));
  });

  // After the wedding day neither the date nor the goal could be saved any more: the server takes
  // only a day to come, and the date picker cannot open on a day before its first one.
  test('an occasion that has passed is not sent again with a new goal', () {
    GoalRoadmapSelection? edited(DateTime day) => GoalRoadmapDraft(
          ProgressGoalModel(goal: ProgressGoalType.loseFat, eventType: GoalEventType.wedding, eventDate: day, eventLabel: 'فرح', expectedMinKg: 6, expectedMaxKg: 10),
          today: DateTime(2026, 12, 27, 21),
        ).build(coach: true);

    final over = edited(DateTime(2026, 12, 27))!;
    expect((over.eventType, over.eventDate, over.eventLabel, over.expectedMinKg), (null, null, null, 6));
    expect(edited(DateTime(2026, 12, 28))!.eventType, GoalEventType.wedding);
  });

  test('the coach range input needs both numbers, smallest first, within 0.5–50', () {
    expect(ExpectedRangeInput.parse('', '').isValid, isTrue);
    expect(ExpectedRangeInput.parse('7', '11').isValid, isTrue);
    expect(ExpectedRangeInput.parse('7', '').isValid, isFalse);
    final arabicKeyboard = ExpectedRangeInput.parse('٣٫٥', '٦');
    expect((arabicKeyboard.isValid, arabicKeyboard.min, arabicKeyboard.max), (true, 3.5, 6));
    expect(ExpectedRangeInput.parse('11', '7').isValid, isFalse);
    expect(ExpectedRangeInput.parse('5', '60').isValid, isFalse);
  });
}
