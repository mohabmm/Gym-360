import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_core/src/progress_journey/widgets/goal_roadmap_fields.dart';
import 'package:intl/date_symbol_data_local.dart';

const _six = WayToGo(toGo: 6);
const _karim = Estimator('كريم');

void _aroundTheDayTests() {
  ProgressJourney wedding(DateTime day) => ProgressJourney.from(ProgressJourneyModel(
        userId: 'm1',
        entries: const [],
        goal: ProgressGoalModel(goal: ProgressGoalType.loseFat, targetWeight: 80, eventType: GoalEventType.wedding, eventDate: day),
      ));
  final wed = DateTime(2027, 1, 17);
  const s = GoalRoadmapStrings(true);
  String countdown(DateTime now) => s.countdown(GoalRoadmap.of(wedding(wed), now)!).split(' · ').last;

  test('the last week is counted in days', () {
    expect(countdown(DateTime(2027, 1, 3, 23)), 'فاضل أسبوعين');
    expect(countdown(DateTime(2027, 1, 12, 23)), 'فاضل 5 أيام');
    expect(countdown(DateTime(2027, 1, 15, 9)), 'فاضل يومين');
    expect(countdown(DateTime(2027, 1, 16, 23)), 'بكرة');
    expect(countdown(DateTime(2027, 1, 17, 1)), 'النهارده');
  });

  test('on the day nobody is told what they still have to lose', () {
    final today = GoalRoadmap.of(wedding(wed), DateTime(2027, 1, 17, 9))!;

    expect(today.isToday, isTrue);
    expect(s.headline(ProgressGoalType.loseFat, today, _six), 'يومك جه! مبروك على كل اللي وصلتله');
    expect(today.expected, isNull);
  });

  test('only a celebration is congratulated; a doctor and Ramadan have words of their own', () {
    String onTheDay(GoalEventType type) => s.headline(
        ProgressGoalType.loseFat, GoalRoadmap(eventType: type, eventDate: wed, weeksLeft: 0, daysLeft: 0, phases: const []), _six);

    for (final happy in [GoalEventType.wedding, GoalEventType.summer, GoalEventType.other]) {
      expect(onTheDay(happy), contains('مبروك'), reason: happy.name);
    }
    expect(onTheDay(GoalEventType.health), 'النهارده معادك. كمّل مع الكابتن، صحتك تستاهل.');
    expect(onTheDay(GoalEventType.ramadan), 'رمضان كريم! كمّل مع الكابتن على اللي وصلتله.');
  });

  test('once it has passed there is no countdown to it any more', () {
    expect(GoalRoadmap.of(wedding(wed), DateTime(2027, 1, 18, 0, 5)), isNull);
  });

  test('an occasion with no name of its own reads as Arabic', () {
    String before(GoalEventType type) => s.headline(
        ProgressGoalType.loseFat, GoalRoadmap(eventType: type, eventDate: wed, weeksLeft: 3, phases: const []), _six);
    expect(before(GoalEventType.wedding), 'تنزل 6 كجم قبل الفرح');
    expect(before(GoalEventType.health), 'تنزل 6 كجم بنصيحة دكتور');
    expect(before(GoalEventType.other), 'تنزل 6 كجم قبل المناسبة');
  });
}

/// "5 to 8 kg in 11 weeks" became "in 3 weeks", and a loss became a gain, in the coach's name.
void _whatTheCoachSaidTests() {
  final now = DateTime(2026, 12, 28);
  final wedding = DateTime(2027, 3, 13);
  const s = GoalRoadmapStrings(true);

  GoalRoadmap roadmap({DateTime? date, ProgressGoalType type = ProgressGoalType.loseFat}) => GoalRoadmap.of(
      ProgressJourney.from(ProgressJourneyModel(
        userId: 'm1',
        entries: const [],
        goal: ProgressGoalModel.tryFromJson({
          'goal': type.name,
          'targetWeight': 80,
          'setBy': 'm1',
          'eventType': 'Wedding',
          'eventDate': (date ?? wedding).toIso8601String().substring(0, 10),
          'expectedMinKg': 5,
          'expectedMaxKg': 8,
          'expectedSetBy': 'c1',
          'expectedForGoal': 'LoseFat',
          'expectedForDate': '2027-03-13',
          'expectedSetAt': '2026-12-20T10:00:00',
        }),
      )),
      now)!;

  test('is told with their own numbers, their day and their date', () {
    final mine = roadmap();

    expect(s.expected(mine, _karim), 'تقدير كابتن كريم يوم 20 ديسمبر: نزول 5 – 8 كجم لحد 13 مارس');
    expect(mine.beforeTheChange, isNull);
  });

  for (final (what, changed) in [
    ('an earlier date', roadmap(date: DateTime(2027, 1, 18))),
    ('a goal to build muscle', roadmap(type: ProgressGoalType.buildMuscle)),
  ]) {
    test('stays as it was after the member picked $what, and is not the estimate any more', () {
      expect(changed.expected!.fromCoach, isFalse);
      expect(s.beforeTheChange(changed.beforeTheChange!, _karim),
          startsWith('تقدير كابتن كريم يوم 20 ديسمبر: نزول 5 – 8 كجم لحد 13 مارس. ده كان قبل ما هدفك يتغيّر'));
    });
  }

  test('the card promises no more than that, and the target comes after', () {
    final mine = roadmap();
    final (far, near) = (const WayToGo(targetKg: 80, toGo: 9.8), const WayToGo(targetKg: 80, toGo: 6));

    expect(s.headline(ProgressGoalType.loseFat, mine, far), 'تنزل 5 – 8 كجم قبل الفرح');
    expect(s.restOfTheWay(mine, far), 'وهدفك 80 كجم نكمّله بعدها');
    expect(s.headline(ProgressGoalType.loseFat, mine, near), 'تنزل 6 كجم قبل الفرح');
    expect(s.restOfTheWay(mine, near), isNull);
  });
}

void _expectedResultTests() {
  ProgressGoalModel goal(ProgressGoalType type, {double? target, double? min, double? max}) =>
      ProgressGoalModel(goal: type, targetWeight: target, expectedMinKg: min, expectedMaxKg: max, expectedForGoal: min == null ? null : type);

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
}

void _phaseTests() {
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

  test('the plan runs through the day itself; after it there is no plan, so the app asks for a new date', () {
    final journey = ProgressJourney.from(ProgressJourneyModel(
      userId: 'm',
      entries: const [],
      goal: ProgressGoalModel(
        goal: ProgressGoalType.loseFat,
        eventType: GoalEventType.wedding,
        eventDate: DateTime(2026, 12, 10),
      ),
    ));
    expect(GoalRoadmap.of(journey, DateTime(2026, 12, 10, 23))!.weeksLeft, 1);
    expect(GoalRoadmap.of(journey, DateTime(2026, 12, 11)), isNull);
  });

  test('weeks until the event round up and never go below 1', () {
    final now = DateTime(2026, 12, 9, 22);
    expect(GoalRoadmap.weeksUntil(DateTime(2026, 12, 23), now), 2);
    expect(GoalRoadmap.weeksUntil(DateTime(2026, 12, 24), now), 3);
    expect(GoalRoadmap.weeksUntil(DateTime(2026, 12, 10), now), 1);
  });

  group('a member already in a package', () {
    test('has no trial week: the plan starts with the real work', () {
      expect(GoalRoadmap.phasesFor(12, trial: false).map((p) => (p.phase, p.startWeek, p.endWeek)), [
        (RoadmapPhase.foundation, 1, 3),
        (RoadmapPhase.main, 4, 8),
        (RoadmapPhase.finish, 9, 12),
      ]);
      expect(GoalRoadmap.phasesFor(1, trial: false).map((p) => (p.phase, p.startWeek, p.endWeek)), [(RoadmapPhase.finish, 1, 1)]);
    });
  });
}

void _savedGoalTests() {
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
    expect((over.eventType, over.eventDate, over.eventLabel, over.expectedMinKg), (null, null, null, null));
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

void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  _phaseTests();
  group('around the day', _aroundTheDayTests);

  group('expected result', _expectedResultTests);
  group('what the coach expects', _whatTheCoachSaidTests);

  _savedGoalTests();
}
