import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_flow.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/test_api_client.dart';
import 'plan_page_harness.dart';

/// The coach changes a client's plan: exactly that change reaches the client, and nothing else moves.
late TestApiClient t;

final _restOf2Minutes = find.widgetWithText(ChoiceChip, const PlanStrings(false).rest(120));

Map<String, dynamic> _planJson() => {
      'summary': {
        'id': 'plan-1',
        'traineeId': kClientId,
        'trainerId': kTrainerId,
        'name': 'Push & legs',
        'goal': 'MuscleGain',
        'durationWeeks': 1,
        'daysPerWeek': 2,
        'workoutCount': 2,
        'startDate': '2026-12-01',
        'status': 'Active',
        'version': 2,
        'updatedAt': '2026-12-01T08:00:00Z',
      },
      'document': planBodyJson(),
    };

Future<void> _edit(WidgetTester tester, {String locale = 'en'}) async {
  t.adapter.onPut(ApiEndpoints.trainingPlanById('plan-1'), respond: (_) => t.adapter.ok(_planJson()));
  final page = Scaffold(
    body: Builder(
      builder: (context) =>
          TextButton(onPressed: () => editClientPlan(context, TrainingPlanModel.fromJson(_planJson())), child: const Text('edit')),
    ),
  );
  await pumpPlanPage(tester, t, page, locale: locale);
  await tapAndSettle(tester, find.text('edit'));
}

Future<List<PlanDayModel>> _saved(WidgetTester tester) async {
  await tapAndSettle(tester, find.text('Save changes'));
  return sentDays(t, 'PUT');
}

List<String> _names(PlanDayModel day) => [for (final e in day.exercises) e.name];

void main() {
  setUp(() => t = buildTestApiClient());
  _exerciseTests();
  _dayTests();
}

void _exerciseTests() {
  testWidgets('a new rest for one exercise changes that one only, and keeps its reps, effort and note', (tester) async {
    await _edit(tester);

    await tapAndSettle(tester, find.text('Bench press'));
    await tapAndSettle(tester, _restOf2Minutes);
    await tapAndSettle(tester, find.text('Done'));
    final push = (await _saved(tester)).first;

    expect(_names(push), ['Bench press', 'Dips']);
    final bench = push.exercises.first;
    expect((bench.key, bench.restSeconds, bench.reps, bench.rpe, bench.notes), ('p1', 120, '8-10', 8.0, 'slow'));
    expect(push.exercises.last.restSeconds, 60);
  });

  testWidgets('closing the exercise without Done changes nothing', (tester) async {
    await _edit(tester);

    await tapAndSettle(tester, find.text('Bench press'));
    await tapAndSettle(tester, _restOf2Minutes);
    await tester.tapAt(const Offset(600, 40));
    await tester.pumpAndSettle();

    expect((await _saved(tester)).first.exercises.first.restSeconds, 60);
  });

  testWidgets('a removed exercise is gone from the plan, the others stay in order', (tester) async {
    await _edit(tester);

    await tapAndSettle(tester, find.byTooltip('Remove').first);

    final days = await _saved(tester);
    expect(_names(days.first), ['Dips']);
    expect(_names(days.last), ['Squat']);
  });

  testWidgets('dragging an exercise down changes the order the client trains in', (tester) async {
    await _edit(tester);

    final handle = tester.getCenter(find.byIcon(Icons.drag_indicator).first);
    final gesture = await tester.startGesture(handle);
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(_names((await _saved(tester)).first), ['Dips', 'Bench press']);
  });
}

void _dayTests() {
  testWidgets('a duplicated day comes right after, as a new day the client has not done yet', (tester) async {
    await _edit(tester);

    await tapAndSettle(tester, find.byType(PopupMenuButton<String>).first);
    await tapAndSettle(tester, find.text('Duplicate day'));

    final days = await _saved(tester);
    expect([for (final d in days) (d.key, d.title)], [('push', 'Push'), ('', 'Push'), ('legs', 'Legs')]);
    expect([for (final e in days[1].exercises) (e.key, e.name)], [('', 'Bench press'), ('', 'Dips')]);
  });

  testWidgets('a deleted day is the one the coach chose', (tester) async {
    await _edit(tester);

    await tapAndSettle(tester, find.byType(PopupMenuButton<String>).first);
    await tapAndSettle(tester, find.text('Delete day'));

    expect([for (final d in await _saved(tester)) d.key], ['legs']);
  });

  testWidgets('a day renamed in Arabic is what the client reads, and stays the same day', (tester) async {
    await _edit(tester, locale: 'ar');

    await tester.enterText(find.widgetWithText(TextFormField, 'Push'), 'صدر وكتف');
    await tapAndSettle(tester, find.text('احفظ التعديلات'));

    final push = sentDays(t, 'PUT').first;
    expect((push.key, push.displayTitle(true)), ('push', 'صدر وكتف'));
  });

  testWidgets('separate weeks: a change in week 2 stays in week 2', (tester) async {
    await _edit(tester);

    await tapAndSettle(tester, find.byIcon(Icons.add_circle_outline).first);
    await tapAndSettle(tester, find.text('Same days every week'));
    await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'Week 2'));
    await tapAndSettle(tester, find.byTooltip('Remove').first);
    await tapAndSettle(tester, find.text('Save changes'));

    final body = t.adapter.recorded.lastWhere((r) => r.method == 'PUT').bodyAsMap!['content'] as Map;
    final weeks = PlanDocumentModel.fromJson(Map<String, dynamic>.from(body['document'] as Map)).weeks;
    expect([for (final w in weeks) _names(w.days.first)], [
      ['Bench press', 'Dips'],
      ['Dips'],
    ]);
  });
}
