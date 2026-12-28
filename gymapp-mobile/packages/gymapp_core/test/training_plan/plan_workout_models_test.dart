import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

PlanDocumentModel _twoWeeks() => const PlanDocumentModel(weeks: [
      PlanWeekModel(week: 2, days: [PlanDayModel(key: 'w2a', title: 'A'), PlanDayModel(key: 'w2b', title: 'B')]),
      PlanWeekModel(week: 1, days: [PlanDayModel(key: 'w1a', title: 'A'), PlanDayModel(key: 'w1b', title: 'B')]),
    ]);

void main() {
  test('slots run week by week in order', () {
    final slots = PlanSlot.of(_twoWeeks());
    expect(slots.map((s) => s.day.key), ['w1a', 'w1b', 'w2a', 'w2b']);
    expect(slots.map((s) => s.index), [0, 1, 2, 3]);
  });

  test('my plan is read with the last weights the coach wrote', () {
    final model = MyPlanModel.fromJson({
      'plan': {
        'summary': {'id': 'p1', 'name': 'P', 'startDate': '2026-11-21', 'updatedAt': '2026-11-21T00:00:00Z'},
        'document': {'weeks': []},
      },
      'cursor': {'nextDayKey': 'd1', 'lastDoneIndex': -1, 'total': 3, 'doneToday': false, 'doneKeys': []},
      'stats': {'thisWeek': 1, 'weekTarget': 3, 'thisMonth': 4, 'lastWorkoutOn': '2026-11-22'},
      'lastWeights': {'e1': 42.5},
    });
    expect(model.lastWeights['e1'], 42.5);
    expect((model.stats.thisWeek, model.cursor.nextDayKey), (1, 'd1'));
  });
}
