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

Map<String, dynamic> _planJson({bool arabicNames = false}) => {
      'summary': {
        if (arabicNames) 'nameAr': 'دفع ورجل',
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
      'document': arabicNames ? _withArabicDays(planBodyJson()) : planBodyJson(),
    };

Map<String, dynamic> _withArabicDays(Map<String, dynamic> document) {
  final days = (document['weeks'] as List).single['days'] as List;
  for (final (i, name) in ['صدر', 'رجل'].indexed) {
    (days[i] as Map)['titleAr'] = name;
  }
  return document;
}

Map<String, dynamic> _sentContent() =>
    Map<String, dynamic>.from(t.adapter.recorded.lastWhere((r) => r.method == 'PUT').bodyAsMap!['content'] as Map);

Future<void> _edit(WidgetTester tester, {String locale = 'en', bool arabicNames = false}) async {
  t.adapter.onPut(ApiEndpoints.trainingPlanById('plan-1'), respond: (_) => t.adapter.ok(_planJson()));
  final page = Scaffold(
    body: Builder(
      builder: (context) =>
          TextButton(onPressed: () => editClientPlan(context, TrainingPlanModel.fromJson(_planJson(arabicNames: arabicNames))), child: const Text('edit')),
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
  _nameTests();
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

void _nameTests() {
  testWidgets('a day and a plan renamed by a coach who reads English do not keep their old Arabic names', (tester) async {
    await _edit(tester, arabicNames: true);

    await tester.enterText(find.widgetWithText(TextFormField, 'Push'), 'Legs again');
    await tester.enterText(find.widgetWithText(TextFormField, 'Push & legs'), 'Only legs');
    final days = await _saved(tester);

    expect([for (final d in days) d.displayTitle(true)], ['Legs again', 'رجل'], reason: 'only the renamed day');
    expect(_sentContent()['nameAr'], isNull);
  });

  testWidgets('a name typed back as it was keeps its Arabic one', (tester) async {
    await _edit(tester, arabicNames: true);

    final (plan, day) = (find.byType(TextFormField).at(0), find.byType(TextFormField).at(1));
    for (final (field, typed) in [(day, 'Pus'), (day, 'Push'), (plan, 'Push'), (plan, 'Push & legs')]) {
      await tester.enterText(field, typed);
    }

    expect((await _saved(tester)).first.displayTitle(true), 'صدر');
    expect(_sentContent()['nameAr'], 'دفع ورجل');
  });

  testWidgets('a library that cannot be searched says so, and the name can still be written', (tester) async {
    t.adapter.onGet(ApiEndpoints.planExercises, respond: (_) => t.adapter.error(500));
    await _edit(tester);

    await tapAndSettle(tester, find.text('Add exercise').first);
    await tester.enterText(find.byType(TextField).last, 'Sled');
    await tester.pumpAndSettle();
    expect(find.text('Could not search the library. Try again, or write the name.'), findsOneWidget);
    await tapAndSettle(tester, find.textContaining('Sled').last);
    await tapAndSettle(tester, find.text('Done'));

    expect(_names((await _saved(tester)).first), ['Bench press', 'Dips', 'Sled']);
  });
}
